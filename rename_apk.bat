@echo off
echo Renaming Android APK files...

set APP_NAME=expense_distribution_app
set VERSION=6.2.0+10

if exist "build\app\outputs\flutter-apk\app-armeabi-v7a-release.apk" (
    ren "build\app\outputs\flutter-apk\app-armeabi-v7a-release.apk" "%APP_NAME%_armeabi-v7a_%VERSION%.apk"
    echo Renamed: app-armeabi-v7a-release.apk -> %APP_NAME%_armeabi-v7a_%VERSION%.apk
)

if exist "build\app\outputs\flutter-apk\app-arm64-v8a-release.apk" (
    ren "build\app\outputs\flutter-apk\app-arm64-v8a-release.apk" "%APP_NAME%_arm64-v8a_%VERSION%.apk"
    echo Renamed: app-arm64-v8a-release.apk -> %APP_NAME%_arm64-v8a_%VERSION%.apk
)

if exist "build\app\outputs\flutter-apk\app-x86-64-release.apk" (
    ren "build\app\outputs\flutter-apk\app-x86-64-release.apk" "%APP_NAME%_x86-64_%VERSION%.apk"
    echo Renamed: app-x86-64-release.apk -> %APP_NAME%_x86-64_%VERSION%.apk
)

echo APK renaming completed!
pause