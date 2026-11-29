# Student Academic Performance Analysis and Prediction System

## Run on Android

From this directory run `flutter pub get`, connect an Android device with USB debugging enabled, then run `flutter run`. Use a faculty account in the Firebase project configured in the app. The backend and Firestore rules check for a faculty document at `faculty/{Firebase Auth uid}` with `active: true` and `role: faculty`. Firebase Authentication must have Email/Password enabled and the project must have the supplied Firestore rules deployed. Manage faculty approvals with the project administrator.

## Run the prediction service

On the Mac, in a separate terminal, change into `ml_backend`. Use an existing authorized Firebase Admin environment for the same Firebase project. For example, configure Application Default Credentials through your normal Google Cloud setup. Keep server credentials outside the Flutter project and APK.

```sh
python3 -m venv .venv
source .venv/bin/activate
python -m pip install -r requirements.txt
python -m uvicorn main:app --host 127.0.0.1 --port 8000
```

With the phone connected, run `adb reverse tcp:8000 tcp:8000` on the Mac. In the app, sign in, open **Predict**, enter two earlier grades from 0–20, select study time and previous failures, then tap **Predict Performance**. The packaged Random Forest uses the UCI secondary-school mathematics dataset. Its four inputs differ from the marks and attendance totals shown on the dashboard. The result is a demonstration estimate.

For an independently reachable backend, supply its full HTTPS endpoint when building, for example `--dart-define=PREDICTION_URL=https://YOUR-SERVER/predict`. The default endpoint uses USB forwarding. The APK requires a separately running backend for predictions.

## Records and reports

- On the first sign-in on a device after this update, set a personal Firebase password before opening student records. The password change updates Firebase Authentication; the one-time setup marker is stored on that device.
- In **Students**, use the import icon to select a UTF-8 CSV or an `.xlsx` workbook. The first worksheet must start with the header below. Import up to 100 students per file, with unique USNs and semesters 1–8. The import validates the entire group before adding records.
- In the Android app, use the scanner icon to photograph a labeled student marks sheet or a table with **USN**, **Name**, and **Marks** columns. For a table, enter the shared course, semester, section, subject, maximum marks and attendance once. Review the OCR results before saving. OCR runs on the device; clear printed sheets work best.
- Open a student to enter subject marks and class counts. Use **Save student PDF** from their academic summary, or **Save class PDF** on the dashboard after choosing course, semester and section. In the Android print dialog select **Save as PDF**.
- The dashboard groups subject results and shows current-semester comparisons when multiple semesters match. Warning thresholds can be adjusted for the current signed-in session. Historical performance across past semesters would require retaining dated assessment history.

```csv
usn,name,course,semester,section
DEMO001,Example Student,CSE,3,A
```

## Check and build

```sh
flutter analyze
flutter test
flutter build apk --release
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

The project's existing signing configuration uses the local debug key for a college demonstration. A store release requires a publication signing key. After installation, verify login, faculty permissions, student and academic edits, CSV rejection and import, dashboard totals, PDF saving, and a prediction on the connected phone.
