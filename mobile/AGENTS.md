# Flutter scope
Read root AGENTS plus PRODUCT/API before relevant work. M0 Flutter health screen
exists; preserve this file when regenerating platform scaffold. Consult STATUS.

- Android and iOS; feature-oriented modules. Use one consistent state/navigation
  approach chosen at M0, not multiple frameworks for different screens.
- Backend is money/schedule authority. Do not recompute forecasts in widgets or
  expose provider credentials in Dart, assets, --dart-define or source control.
- Monetary DTOs remain decimal strings/integer minor units. Format IDR separately.
- Text/voice/manual are explicit alternatives. Voice transcript preview is editable
  and Send is separate from record stop; draft review and confirmation still apply.
- Confirm screens show interpreted amount, direction, date and classification;
  clarification nulls are not silently prefilled. Repeated tap/retry reuses one
  logical operation's idempotency key. New action generates a different key.
- Push denial/revocation does not block features. Refresh OS status on resume,
  sync known state to backend, refresh in-app warnings; show delivery limitations.
  Microphone denial leaves text/manual. Handle Android/iOS platform differences.
- UI supports loading, empty, offline, validation, stale and service-unavailable
  states. Avoid success UI before authoritative commit; do not imply offline sync.
- Synthetic data in screenshots/tests; app secure storage for login secrets,
  owner separation on logout/account switch; clear account-scoped local caches.
- Bahasa Indonesia UI, readable typography, labeled controls, errors near fields,
  accessible focus/tap targets. Explanations label forecasts as conditional.
- Use widget tests for transcript->Send->draft->confirm and push-off screens;
  real-device UAT for OS permissions/notifications/microphone. iOS signing and
  build validation require a suitable macOS/Xcode environment, not Windows claims.
