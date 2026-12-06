# انتشار پروژه و Setup در GitHub

## بارگذاری سورس

در GitHub یک repository خالی بسازید. اگر ZIP پروژه را در پوشهٔ Downloads دارید، ابتدا با این دستورها آن را استخراج کنید:

```powershell
$ErrorActionPreference = 'Stop'
$zip = Join-Path $env:USERPROFILE 'Downloads\CallPopup-Issabel-v2.4-GitHub.zip'
$destination = 'C:\Install'
$project = Join-Path $destination 'CallPopup-Issabel-v2.4'

if (-not (Test-Path -LiteralPath $zip -PathType Leaf)) {
    throw "فایل ZIP پیدا نشد: $zip"
}

New-Item -ItemType Directory -Force -Path $destination | Out-Null
Expand-Archive -LiteralPath $zip -DestinationPath $destination -Force
Set-Location $project
```

قبل از اجرای دستورات Git زیر، `YOUR-USER` و `YOUR-REPOSITORY` را با مقادیر خود عوض کنید:

```powershell
Set-Location 'C:\Install\CallPopup-Issabel-v2.4'
git init
git add .
git commit -m "Prepare Call Popup 2.4.0"
git branch -M main
git remote add origin 'https://github.com/YOUR-USER/YOUR-REPOSITORY.git'
git push -u origin main
```

## ساخت خودکار Release ویندوز

در ریشهٔ پروژه، برچسب نسخه را push کنید:

```powershell
git tag v2.4.0
git push origin v2.4.0
```

فایل `.github/workflows/release-installer.yml` سورس را روی runner ویندوزی می‌سازد، Inno Setup را اجرا می‌کند، بستهٔ Issabel را آماده می‌کند و هر دو فایل `CallPopup-Setup-v2.4.0.exe` و `CallPopup-Issabel-v2.4.0.zip` را به Release همان tag پیوست می‌کند. در تنظیمات repository، GitHub Actions باید فعال باشد و workflow اجازهٔ نوشتن Release داشته باشد.

## ساخت دستی روی ویندوز

اگر نمی‌خواهید workflow اجرا کنید، Visual Studio Build Tools و Inno Setup 6 را نصب کنید و در ریشهٔ پروژه اجرا کنید:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File '.\build-release.ps1'
```

فایل خروجی:

```text
release\CallPopup-Setup-v2.4.0.exe
```

برای ساخت بستهٔ Issabel نیز در PowerShell ریشهٔ پروژه این دستورها را اجرا کنید:

```powershell
$ErrorActionPreference = 'Stop'
$packageName = 'CallPopup-Issabel-v2.4.0'
$packageRoot = Join-Path (Get-Location) "release\$packageName"
$archive = Join-Path (Get-Location) "release\$packageName.zip"

New-Item -ItemType Directory -Force -Path (Join-Path $packageRoot 'server') | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $packageRoot 'docs') | Out-Null
Copy-Item '.\server\*' -Destination (Join-Path $packageRoot 'server') -Recurse -Force
Copy-Item '.\docs\INSTALL-ISSABEL.fa.md' -Destination (Join-Path $packageRoot 'docs\INSTALL-ISSABEL.fa.md') -Force
Compress-Archive -Path $packageRoot -DestinationPath $archive -Force
Test-Path -LiteralPath $archive
```

سپس در GitHub از **Releases → Draft a new release** یک Release با tag `v2.4.0` بسازید و هر دو فایل `release\CallPopup-Setup-v2.4.0.exe` و `release\CallPopup-Issabel-v2.4.0.zip` را به آن اضافه کنید.

## مواردی که نباید commit شوند

- کلید استقرار مرکزی Issabel.
- کلیدهای ۶۴ کاراکتری دستگاه‌ها.
- رمز AMI یا فایل تنظیمات واقعی سرور.
- خروجی‌های محلی build، فایل‌های log و backupهای Issabel.

در این مخزن کلید یا رمز عملیاتی قرار ندهید. نصاب Issabel برای AMI رمز تازه تولید می‌کند.
