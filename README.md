# Farzin Call Popup for Issabel

[English](#english) | [فارسی](#فارسی)

![Call Popup for Issabel](assets/callpopup-banner.svg)

## English

Windows call notifications for Issabel, with a central dashboard, per-device credentials, Windows service heartbeat, and a guided Windows installer.

**Version:** `2.4.0`

### Quick start

1. Copy `CallPopup-Issabel-v2.4.zip` to `/root` on Issabel and follow [the Issabel installation guide](docs/INSTALL-ISSABEL.fa.md).
2. Sync extensions and register each computer in the **Call Popup** menu.
3. Download `CallPopup-Setup-v2.4.0.exe` from GitHub Releases. Create a device key for that computer in Issabel.
4. Run Setup as a local administrator, enter the HTTPS API URL, assigned extension, and device key, then finish the wizard.

See the [Windows installation guide](docs/INSTALL-WINDOWS.fa.md) and [GitHub publishing guide](docs/PUBLISH-GITHUB.fa.md). The full Persian project guide is [README.fa.md](README.fa.md).

### Features

- Call popups for direct extensions and Issabel queue members.
- Busy Assistant event support.
- Automatic Windows service installation and a 60-second service heartbeat.
- A separate tray application for showing notifications in the signed-in user's desktop session.
- Unique device credentials protected with Windows DPAPI.
- A guided Inno Setup installer and a GitHub Actions workflow that publishes the installer when a version tag is pushed.
- Issabel installation with prerequisite checks and a dated backup.

### Requirements

- Issabel V5 / supported RHEL-family layout described in the installation guide.
- Windows 10 or later with .NET Framework 4.8.1.
- Local Administrator rights on each Windows computer to install the service. Domain Admin membership is not required.

### Repository map

| Path | Purpose |
| --- | --- |
| `server/` | Issabel module, API, database schema, and AMI event service |
| `client/CallPopup/` | Windows tray app, service, and build script |
| `deployment/` | WinRM deployment and the guided installer source |
| `integration/` | Guarded Busy Assistant patch |
| `docs/` | Installation and GitHub publishing instructions |
| `.github/workflows/` | Installer build and Release workflow |

### Security

Never commit the central deployment key, device keys, or AMI credentials. The Issabel installer creates a random AMI secret on the PBX. Use a separate device key for each computer.

---

## فارسی

### پاپ‌آپ تماس فرزین برای Issabel

اعلان تماس ویندوزی برای Issabel، همراه با پنل مرکزی، کلید جداگانه برای هر دستگاه، سرویس ویندوزی برای ارسال وضعیت و نصب‌کنندهٔ مرحله‌ای ویندوز.

**نسخه:** `2.4.0`

### شروع سریع

1. فایل `CallPopup-Issabel-v2.4.zip` را در مسیر `/root` روی Issabel قرار دهید و [راهنمای نصب Issabel](docs/INSTALL-ISSABEL.fa.md) را اجرا کنید.
2. داخلی‌ها را همگام کنید و هر کامپیوتر را از منوی **Call Popup** ثبت کنید.
3. فایل `CallPopup-Setup-v2.4.0.exe` را از بخش **Releases** گیت‌هاب دانلود کنید. در Issabel برای آن کامپیوتر یک کلید دستگاه بسازید.
4. نصب‌کننده را با دسترسی Administrator محلی اجرا کنید، آدرس HTTPS مربوط به API، داخلی تخصیص‌یافته و کلید همان دستگاه را وارد کنید و مراحل نصب را به پایان برسانید.

برای جزئیات بیشتر، [راهنمای نصب ویندوز](docs/INSTALL-WINDOWS.fa.md)، [راهنمای انتشار در GitHub](docs/PUBLISH-GITHUB.fa.md) و [نسخهٔ مستقل فارسی راهنمای پروژه](README.fa.md) را ببینید.

### امکانات

- نمایش اعلان تماس برای تماس‌های مستقیم با داخلی و تماس‌های صف‌های Issabel.
- پشتیبانی از رویدادهای Busy Assistant.
- نصب خودکار سرویس ویندوزی و ارسال وضعیت سرویس هر ۶۰ ثانیه.
- برنامهٔ جداگانهٔ سینی ویندوز برای نمایش اعلان‌ها در نشست کاربر واردشده.
- محافظت از کلید اختصاصی هر دستگاه با Windows DPAPI.
- نصب‌کنندهٔ مرحله‌ای Inno Setup و گردش GitHub Actions برای ساخت و انتشار نصب‌کننده با ارسال تگ نسخه.
- نصب Issabel همراه با بررسی پیش‌نیازها و تهیهٔ نسخهٔ پشتیبان تاریخ‌دار.

### پیش‌نیازها

- Issabel V5 یا ساختار پشتیبانی‌شدهٔ خانوادهٔ RHEL که در راهنمای نصب توضیح داده شده است.
- Windows 10 یا جدیدتر به‌همراه .NET Framework 4.8.1.
- برای نصب سرویس روی هر کامپیوتر، دسترسی Administrator محلی لازم است؛ عضویت در گروه Domain Admin لازم نیست.

### ساختار مخزن

| مسیر | کاربرد |
| --- | --- |
| `server/` | ماژول Issabel، API، ساختار پایگاه‌داده و سرویس رویدادهای AMI |
| `client/CallPopup/` | برنامهٔ سینی ویندوز، سرویس ویندوزی و اسکریپت ساخت |
| `deployment/` | استقرار WinRM و سورس نصب‌کنندهٔ مرحله‌ای |
| `integration/` | وصلهٔ کنترل‌شده برای Busy Assistant |
| `docs/` | راهنماهای نصب و انتشار در GitHub |
| `.github/workflows/` | گردش ساخت نصب‌کننده و انتشار Release |

### امنیت

کلید استقرار مرکزی، کلید دستگاه‌ها و اطلاعات AMI را در مخزن قرار ندهید. نصب‌کنندهٔ Issabel یک رمز AMI تصادفی روی PBX می‌سازد. برای هر کامپیوتر از کلید دستگاه جداگانه استفاده کنید.
