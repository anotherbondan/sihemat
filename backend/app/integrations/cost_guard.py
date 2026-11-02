"""In-process readiness seam. Never enables providers or touches user balances.

One guard instance per budget scope. Not safe across processes/restarts. Expired
reservations are charged at their maximum: a timeout is not evidence of no bill.
Release is only for a known unbilled cancellation/failure. No automatic retries.
All amounts are USD Decimal values, bounded to 18 integer/12 fractional digits.
"""

from dataclasses import dataclass, field
from decimal import Decimal, localcontext
from hashlib import sha256
from math import isfinite
from threading import Lock
from time import monotonic


class BudgetError(ValueError):
    """Static messages only; no request IDs, credentials or provider errors."""


def money(value, *, positive=False):
    if (
        not isinstance(value, Decimal)
        or not value.is_finite()
        or value < 0
        or (positive and value == 0)
        or value.as_tuple().exponent < -12
        or value >= Decimal("1000000000000000000")
    ):
        raise BudgetError("Invalid cost configuration or amount")
    return value


@dataclass(repr=False)
class _Reservation:
    maximum: Decimal
    deadline: float
    state: str = "reserved"
    actual: Decimal | None = None


@dataclass(frozen=True)
class BudgetSnapshot:
    spent: Decimal
    reserved: Decimal
    available: Decimal
    enabled: bool


@dataclass(repr=False)
class CostGuard:
    total_cap: Decimal | None = field(default=None, repr=False)
    request_cap: Decimal | None = field(default=None, repr=False)
    reservation_seconds: float = field(default=60, repr=False)
    clock: object = field(default=monotonic, repr=False)

    def __post_init__(self):
        for amount in (self.total_cap, self.request_cap):
            if amount is not None:
                money(amount)
        if not isfinite(self.reservation_seconds) or self.reservation_seconds <= 0:
            raise BudgetError("Invalid reservation timeout")
        self._lock = Lock()
        self._entries = {}
        self._spent = Decimal("0")
        self._reserved = Decimal("0")
        self._unsafe_estimate = False

    def __repr__(self):
        return "CostGuard(<redacted>)"

    def _enabled(self):
        return bool(self.total_cap and self.request_cap and not self._unsafe_estimate)

    @staticmethod
    def _key(request_id):
        if not isinstance(request_id, str) or not 1 <= len(request_id) <= 256:
            raise BudgetError("Invalid reservation identity")
        return sha256(request_id.encode()).digest()

    def _expire(self):
        now = self.clock()
        for entry in self._entries.values():
            if entry.state == "reserved" and now >= entry.deadline:
                self._reserved -= entry.maximum
                self._spent += entry.maximum
                entry.state = "expired"

    def reserve(self, request_id: str, maximum: Decimal):
        """Return True once for a new attempt, False for its in-flight replay.

        A future dispatcher must only send on True. A real retry after a known
        unbilled failure needs release plus a new attempt ID.
        """
        maximum = money(maximum, positive=True)
        key = self._key(request_id)
        with self._lock, localcontext() as context:
            context.prec = 64
            self._expire()
            old = self._entries.get(key)
            if old:
                if old.state == "reserved" and old.maximum == maximum:
                    return False
                raise BudgetError("Reservation identity already used or changed")
            if not self._enabled():
                raise BudgetError("Live budget disabled")
            if (
                maximum > self.request_cap
                or self._spent + self._reserved + maximum > self.total_cap
            ):
                raise BudgetError("Budget exhausted or request cap exceeded")
            self._entries[key] = _Reservation(maximum, self.clock() + self.reservation_seconds)
            self._reserved += maximum
            return True

    def settle(self, request_id: str, actual: Decimal):
        actual = money(actual)
        key = self._key(request_id)
        with self._lock, localcontext() as context:
            context.prec = 64
            self._expire()
            entry = self._entries.get(key)
            if entry is None or entry.state == "released":
                raise BudgetError("Reservation unavailable")
            if entry.state == "settled":
                if entry.actual == actual:
                    return
                raise BudgetError("Settlement already recorded")
            if entry.state == "expired":
                self._spent -= entry.maximum
            else:
                self._reserved -= entry.maximum
            self._spent += actual
            entry.state, entry.actual = "settled", actual
            if actual > entry.maximum:
                self._unsafe_estimate = True
                raise BudgetError("Actual cost exceeded reservation; live budget disabled")

    def release(self, request_id: str):
        """Cancel only a known unbilled attempt; expired uncertain calls stay charged."""
        key = self._key(request_id)
        with self._lock, localcontext() as context:
            context.prec = 64
            self._expire()
            entry = self._entries.get(key)
            if entry is None or entry.state not in {"reserved", "released"}:
                raise BudgetError("Reservation unavailable or billing uncertain")
            if entry.state == "reserved":
                self._reserved -= entry.maximum
                entry.state = "released"

    cancel = release

    def snapshot(self):
        with self._lock, localcontext() as context:
            context.prec = 64
            self._expire()
            return BudgetSnapshot(
                spent=self._spent,
                reserved=self._reserved,
                available=max(
                    Decimal("0"), (self.total_cap or Decimal("0")) - self._spent - self._reserved
                ),
                enabled=self._enabled(),
            )
