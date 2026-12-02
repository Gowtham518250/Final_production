# P0 Baseline

| Item | Baseline |
|---|---|
| Branch | `ui-prod-ready` |
| Commit | `96840e5` |
| Flutter | 3.47.5 |
| Dart | 3.13.4 |
| DevTools | 2.60.0 |
| Analyzer | 0 errors, 550 warnings, 2,040 infos, 2,590 findings |
| Tests | 1,065 passed, 39 skipped, 0 failed |
| P0 analyzer | 0 errors, 550 warnings, 2,041 infos, 2,591 findings |
| P0 tests | 1,068 passed, 39 skipped, 0 failed |
| P1 tests | 1,074 passed, 39 skipped, 0 failed |
| Home checkpoint tests | 1,075 passed, 39 skipped, 0 failed |
| Billing checkpoint tests | 1075 passed, 39 skipped, 0 failed |
| Khata checkpoint tests | 1075 passed, 39 skipped, 0 failed |
| Stock checkpoint tests | 1075 passed, 39 skipped, 0 failed |
| Bills/Transactions checkpoint tests | 1076 passed, 39 skipped, 0 failed |
| Reports checkpoint tests | 1076 passed, 39 skipped, 0 failed |
| More/Settings checkpoint tests | 1076 passed, 39 skipped, 0 failed |
| Online Store/Orders checkpoint tests | 1076 passed, 39 skipped, 0 failed |
| Staff/Attendance checkpoint tests | 1076 passed, 39 skipped, 0 failed |
| GST/Growth checkpoint tests | 1076 passed, 39 skipped, 0 failed |
| Customer App checkpoint tests | 1076 passed, 39 skipped, 0 failed |
| Auth/Onboarding checkpoint tests | 1076 passed, 39 skipped, 0 failed |
| AI Assistant checkpoint tests | 1076 passed, 39 skipped, 0 failed |
| Play debug APK | Built successfully with `assemblePlayDebug` |
| Direct debug APK | Built successfully with `assembleDirectDebug` |

## Reproduction

```powershell
flutter analyze --no-pub
flutter test --no-pub
flutter build apk --debug --flavor play
flutter build apk --debug --flavor direct
```

## Existing worktree

The audit began with a dirty worktree containing broad existing modifications across `lib/`, `pubspec.lock`, and test sources. Those changes were preserved. This file records baseline state only; it does not attribute those modifications to P0.

## Test interpretation

- 39 tests are reported as skipped/pending by the Flutter test runner.
- P0 will not remove or skip tests merely to improve totals.
- No test failure was observed at baseline.

## Build status

- Analyzer: baseline established.
- Test suite: baseline established.
- Signed release AAB: not executed during read-only audit.
- Web release: not executed during P0 baseline capture.
