from concurrent.futures import ThreadPoolExecutor
from decimal import Decimal, localcontext
from threading import Barrier

import pytest

from app.integrations.cost_guard import BudgetError, CostGuard

D = Decimal


@pytest.mark.parametrize("maximum", ["0.25", "1.00"])
def test_single_reservation_and_exact_cap(maximum):
    guard = CostGuard(D("1"), D("1"))
    guard.reserve("attempt", D(maximum))
    assert guard.snapshot().reserved == D(maximum)
    assert guard.snapshot().available == D("1") - D(maximum)


@pytest.mark.parametrize("amount", ["1.01", "2"])
def test_total_and_request_caps(amount):
    for guard in [CostGuard(D("1"), D("2")), CostGuard(D("2"), D("1"))]:
        with pytest.raises(BudgetError):
            guard.reserve("attempt", D(amount))
        assert guard.snapshot().reserved == 0


def test_parallel_reservations_cannot_exceed_cap():
    guard, start = CostGuard(D("1"), D("1")), Barrier(2)

    def reserve(key):
        start.wait(timeout=5)
        try:
            guard.reserve(key, D("0.6"))
            return True
        except BudgetError:
            return False

    with ThreadPoolExecutor(max_workers=2) as pool:
        assert sorted(pool.map(reserve, ["one", "two"])) == [False, True]
    assert guard.snapshot().reserved == D("0.6")


def test_release_after_known_unbilled_failure_and_retry():
    guard = CostGuard(D("1"), D("1"))
    guard.reserve("attempt1", D("1"))
    guard.release("attempt1")
    guard.cancel("attempt1")
    assert guard.snapshot().available == 1
    with pytest.raises(BudgetError):
        guard.reserve("attempt1", D("1"))
    guard.reserve("attempt2", D("1"))
    guard.settle("attempt2", D("0.25"))
    guard.settle("attempt2", D("0.25"))
    assert guard.snapshot().spent == D("0.25")
    assert guard.snapshot().reserved == 0
    assert guard.snapshot().available == D("0.75")
    with pytest.raises(BudgetError):
        guard.settle("attempt2", D("0.5"))
    with pytest.raises(BudgetError):
        guard.release("attempt2")


def test_idempotent_retry_and_exhaustion():
    guard = CostGuard(D("1"), D("1"))
    assert guard.reserve("same-attempt", D("1")) is True
    for _ in range(3):
        assert guard.reserve("same-attempt", D("1")) is False
    assert guard.snapshot().reserved == 1
    with pytest.raises(BudgetError):
        guard.reserve("same-attempt", D("0.5"))
    with pytest.raises(BudgetError):
        guard.reserve("new-attempt", D("0.01"))
    guard.settle("same-attempt", D("1"))
    with pytest.raises(BudgetError):
        guard.reserve("after-settle", D("0.01"))


def test_parallel_replay_authorizes_one_attempt_only():
    guard, start = CostGuard(D("1"), D("1")), Barrier(2)

    def reserve(_):
        start.wait(timeout=5)
        return guard.reserve("same-attempt", D("0.6"))

    with ThreadPoolExecutor(max_workers=2) as pool:
        assert sorted(pool.map(reserve, range(2))) == [False, True]
    assert guard.snapshot().reserved == D("0.6")


def test_timeout_conservatively_accounts_uncertain_bill_and_late_settlement():
    now = [0]
    guard = CostGuard(D("1"), D("1"), reservation_seconds=5, clock=lambda: now[0])
    guard.reserve("attempt", D("1"))
    now[0] = 5
    assert guard.snapshot().reserved == 0
    assert guard.snapshot().spent == 1
    with pytest.raises(BudgetError):
        guard.release("attempt")
    with pytest.raises(BudgetError):
        guard.reserve("retry", D("0.01"))
    guard.settle("attempt", D("0.3"))
    guard.settle("attempt", D("0.3"))
    assert guard.snapshot().available == D("0.7")


@pytest.mark.parametrize(
    "total,per_request",
    [(None, None), (None, D("1")), (D("1"), None), (D("0"), D("1")), (D("1"), D("0"))],
)
def test_unconfigured_or_empty_budget_disables_live(total, per_request):
    guard = CostGuard(total, per_request)
    assert not guard.snapshot().enabled
    with pytest.raises(BudgetError):
        guard.reserve("attempt", D("0.1"))


@pytest.mark.parametrize(
    "invalid", [1.0, "1", D("NaN"), D("Infinity"), D("-1"), D("1e-13"), D("1e18")]
)
def test_costs_require_bounded_exact_decimal(invalid):
    with pytest.raises(BudgetError):
        CostGuard(invalid, D("1"))
    with pytest.raises(BudgetError):
        CostGuard(D("1"), D("1")).reserve("attempt", invalid)


def test_accounting_is_exact_even_with_low_caller_decimal_precision():
    guard = CostGuard(D("1"), D("1"))
    with localcontext() as context:
        context.prec = 2
        guard.reserve("one", D("0.123456789012"))
        guard.reserve("two", D("0.123456789012"))
        guard.settle("one", D("0.111111111111"))
        assert guard.snapshot().reserved == D("0.123456789012")
        assert guard.snapshot().spent == D("0.111111111111")
        assert guard.snapshot().available == D("0.765432099877")


def test_overbilling_records_actual_and_disables_dispatch():
    guard = CostGuard(D("1"), D("1"))
    guard.reserve("one", D("0.1"))
    with pytest.raises(BudgetError):
        guard.settle("one", D("0.2"))
    assert guard.snapshot().spent == D("0.2")
    assert not guard.snapshot().enabled
    with pytest.raises(BudgetError):
        guard.reserve("two", D("0.1"))


def test_ids_secrets_never_appear_in_repr_exception_or_log(caplog):
    secret = "synthetic-secret-only"
    guard = CostGuard(D("1"), D("1"))
    guard.reserve(secret, D("1"))
    for action in [
        lambda: guard.reserve(secret, D("0.5")),
        lambda: guard.settle(secret + "missing", D("0")),
    ]:
        with pytest.raises(BudgetError) as error:
            action()
        assert secret not in str(error.value) + repr(error.value)
    assert secret not in repr(guard) + repr(guard._entries) + caplog.text
