"""Adds permissions and build settings to the generated android folder."""
import pathlib
import re

manifest = pathlib.Path("android/app/src/main/AndroidManifest.xml")
text = manifest.read_text()
perms = """
    <uses-permission android:name="android.permission.INTERNET"/>
    <uses-permission android:name="android.permission.READ_MEDIA_AUDIO"/>
    <uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" android:maxSdkVersion="32"/>
    <uses-permission android:name="android.permission.WRITE_EXTERNAL_STORAGE" android:maxSdkVersion="29"/>
    <uses-permission android:name="android.permission.WAKE_LOCK"/>
    <uses-permission android:name="android.permission.RECORD_AUDIO"/>
    <uses-permission android:name="android.permission.WRITE_SETTINGS"/>
    <uses-permission android:name="android.permission.MANAGE_EXTERNAL_STORAGE"/>
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE"/>
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK"/>
"""
text = text.replace("<application", perms + "    <application", 1)
text = text.replace("<application", '<application android:requestLegacyExternalStorage="true"', 1)
text = text.replace('android:label="music_studio"', 'android:label="myMusic"')

# Lock screen and notification controls (audio_service).
# Our MainActivity handles "Open with" and ringtones.
source = pathlib.Path(__file__).parent / "MainActivity.kt"
target = pathlib.Path("android/app/src/main/kotlin/com/ashishkumar/music_studio/MainActivity.kt")
assert target.exists(), "generated MainActivity.kt not found"
target.write_text(source.read_text())

open_with = """    <intent-filter>
                <action android:name="android.intent.action.VIEW"/>
                <category android:name="android.intent.category.DEFAULT"/>
                <data android:scheme="content"/>
                <data android:scheme="file"/>
                <data android:mimeType="audio/*"/>
            </intent-filter>
        </activity>"""
assert "</activity>" in text, "activity not found"
text = text.replace("</activity>", open_with, 1)

service = """    <service android:name="com.ryanheise.audioservice.AudioService"
            android:foregroundServiceType="mediaPlayback"
            android:exported="true">
            <intent-filter>
                <action android:name="android.media.browse.MediaBrowserService"/>
            </intent-filter>
        </service>
        <receiver android:name="com.ryanheise.audioservice.MediaButtonReceiver"
            android:exported="true">
            <intent-filter>
                <action android:name="android.intent.action.MEDIA_BUTTON"/>
            </intent-filter>
        </receiver>
    </application>"""
text = text.replace("</application>", service, 1)
manifest.write_text(text)

# App icon.
import shutil
shutil.copytree(pathlib.Path(__file__).parent / "icons/android",
                "android/app/src/main/res", dirs_exist_ok=True)

# Stop release builds from removing the notification button icons.
keep = pathlib.Path("android/app/src/main/res/raw/keep.xml")
keep.parent.mkdir(parents=True, exist_ok=True)
keep.write_text('<resources xmlns:tools="http://schemas.android.com/tools" '
                'tools:keep="@drawable/audio_service_*"/>\n')

gradle = pathlib.Path("android/app/build.gradle.kts")
g = gradle.read_text()
g, n = re.subn(r"minSdk\s*=\s*flutter\.minSdkVersion", "minSdk = 24", g)
assert n == 1, "minSdk line not found"
g += '\nandroid {\n    packaging {\n        jniLibs.pickFirsts.add("**/libc++_shared.so")\n    }\n}\n'
g += """
android {
    signingConfigs {
        create("release") {
            storeFile = file(System.getenv("KEYSTORE_PATH"))
            storePassword = System.getenv("KEYSTORE_PASSWORD")
            keyAlias = "musicstudio"
            keyPassword = System.getenv("KEYSTORE_PASSWORD")
        }
    }
    buildTypes {
        getByName("release") {
            signingConfig = signingConfigs.getByName("release")
        }
    }
}
"""
gradle.write_text(g)
