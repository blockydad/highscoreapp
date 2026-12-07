# Pre-launch checklist

Steps to do just before Attract Mode's public launch on Google Play.

## Repository and test builds

1. **Move test builds to Firebase App Distribution first.** Today testers
   install from the `dev-latest` GitHub release
   (`releases/download/dev-latest/highscore-arm64.apk`). Release download links
   stop working once the repository is private, so set up App Distribution
   (Firebase project `attract-mode-286a1`), invite the testers, and confirm a
   build reaches them before going private. The Play Console internal testing
   track also works for this.
2. **Make the GitHub repository private** right before the public launch,
   after step 1 is confirmed working. GitHub Actions and the Firebase deploy
   secrets keep working on a private repository.

## Game Rooms

3. Remove `claude/project-thread-bzw1yo` from the push branches in
   `.github/workflows/firebase-deploy.yml`, so only `main` deploys the backend.
4. Once RevenueCat is linked, set `REQUIRE_PREMIUM=true` in
   `firebase/functions/.env` so the server enforces Premium too.
5. Add the Play app signing key's SHA-1 and SHA-256 (Play Console, App
   integrity) to the Android app in Firebase project settings, then
   re-download `google-services.json`. Without them, Google sign-in fails for
   builds installed from Play.
