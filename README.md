# Farzin Call Popup for Issabel

[English](#english) | [فارسی](#فارسی)

![Call Popup for Issabel](assets/callpopup-banner.svg)

## English

Windows call notifications for Issabel, with a central dashboard, per-device credentials, Windows service heartbeat, and a guided Windows installer.

**Version:** `2.4.0`

### Quick start

1. Download [`CallPopup-Issabel-v2.4.0.zip`](https://github.com/mtsianaki/Call-Popup/releases/download/v2.4.0/CallPopup-Issabel-v2.4.0.zip), copy it to `/root` on Issabel, and follow [the Issabel installation guide](docs/INSTALL-ISSABEL.fa.md).
2. Sync extensions and register each computer in the **Call Popup** menu.
3. Download [`CallPopup-Setup-v2.4.0.exe`](https://github.com/mtsianaki/Call-Popup/releases/download/v2.4.0/CallPopup-Setup-v2.4.0.exe) from GitHub Releases. Create a device key for that computer in Issabel.
4. Run Setup as a local administrator, enter the HTTPS API URL, assigned extension, and device key, then finish the wizard.

See the [Windows installation guide](docs/INSTALL-WINDOWS.fa.md) and [GitHub publishing guide](docs/PUBLISH-GITHUB.fa.md). The full Persian project guide is [README.fa.md](README.fa.md).

### Install after download

#### Issabel

Use WinSCP (SFTP) to copy `CallPopup-Issabel-v2.4.0.zip` to `/root` on the Issabel server. Then connect to Issabel as `root` and run:

```bash
cd /root
if ! command -v unzip >/dev/null 2>&1; then
  if command -v dnf >/dev/null 2>&1; then dnf install -y unzip; else yum install -y unzip; fi
fi
unzip -t /root/CallPopup-Issabel-v2.4.0.zip
unzip -o /root/CallPopup-Issabel-v2.4.0.zip -d /root
cd /root/CallPopup-Issabel-v2.4.0/server
chmod 750 install.sh
bash ./install.sh
systemctl is-active call-popup.service
```

#### Windows

Download `CallPopup-Setup-v2.4.0.exe` to the current user's Downloads folder. In Issabel, sync extensions, register the computer, assign its actual extension, and copy its device key. Open PowerShell as the same user and run:

```powershell
$ErrorActionPreference = 'Stop'
$setup = Join-Path $env:USERPROFILE 'Downloads\CallPopup-Setup-v2.4.0.exe'
if (-not (Test-Path -LiteralPath $setup -PathType Leaf)) {
    throw "Installer not found: $setup"
}
Start-Process -FilePath $setup -Verb RunAs
```

Approve the Windows UAC prompt. In the installer, enter the actual HTTPS API address for Issabel, the assigned extension, and that computer's device key; then choose **Next → Install → Finish**. Use a local Windows Administrator account; Domain Admin is not required. The sample IPs in the guides are reserved documentation addresses and must be replaced with your real addresses.

### Features

- Call popups for direct extensions and Issabel queue members.
- Busy Assistant event support.
- Automatic Windows service installation and a 60-second service heartbeat.
- A separate tray application for showing notifications in the signed-in user's desktop session.
- Unique device credentials protected with Windows DPAPI.
- A guided Inno Setup installer and a GitHub Actions workflow that publishes the Windows installer and Issabel ZIP when a version tag is pushed.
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

1. [`CallPopup-Issabel-v2.4.0.zip`](https://github.com/mtsianaki/Call-Popup/releases/download/v2.4.0/CallPopup-Issabel-v2.4.0.zip) را دانلود کنید، با WinSCP در مسیر `/root` روی Issabel کپی کنید و [راهنمای نصب Issabel](docs/INSTALL-ISSABEL.fa.md) را اجرا کنید.
2. داخلی‌ها را همگام کنید و هر کامپیوتر را از منوی **Call Popup** ثبت کنید.
3. فایل [`CallPopup-Setup-v2.4.0.exe`](https://github.com/mtsianaki/Call-Popup/releases/download/v2.4.0/CallPopup-Setup-v2.4.0.exe) را از بخش **Releases** گیت‌هاب دانلود کنید. در Issabel برای آن کامپیوتر یک کلید دستگاه بسازید.
4. نصب‌کننده را با دسترسی Administrator محلی اجرا کنید، آدرس HTTPS مربوط به API، داخلی تخصیص‌یافته و کلید همان دستگاه را وارد کنید و مراحل نصب را به پایان برسانید.

برای جزئیات بیشتر، [راهنمای نصب ویندوز](docs/INSTALL-WINDOWS.fa.md)، [راهنمای انتشار در GitHub](docs/PUBLISH-GITHUB.fa.md) و [نسخهٔ مستقل فارسی راهنمای پروژه](README.fa.md) را ببینید.

### نصب بعد از دانلود فایل‌ها

#### Issabel

با **WinSCP** و اتصال **SFTP** فایل `CallPopup-Issabel-v2.4.0.zip` را در مسیر `/root` سرور Issabel کپی کنید. سپس با SSH و کاربر `root` به سرور وصل شوید و این دستورها را همان‌جا اجرا کنید:

```bash
cd /root
if ! command -v unzip >/dev/null 2>&1; then
  if command -v dnf >/dev/null 2>&1; then dnf install -y unzip; else yum install -y unzip; fi
fi
unzip -t /root/CallPopup-Issabel-v2.4.0.zip
unzip -o /root/CallPopup-Issabel-v2.4.0.zip -d /root
cd /root/CallPopup-Issabel-v2.4.0/server
chmod 750 install.sh
bash ./install.sh
systemctl is-active call-popup.service
```

اگر دستور آخر `active` نشان داد، سرویس اجراست. پیش از نصب مطمئن شوید سرور Issabel پشتیبانی می‌شود و نسخهٔ پشتیبان دارید.

#### ویندوز

فایل `CallPopup-Setup-v2.4.0.exe` را در پوشهٔ Downloads کاربر ذخیره کنید. در پنل Issabel داخلی‌ها را همگام کنید، کامپیوتر را ثبت کنید، داخلی واقعی همان دستگاه و کلید دستگاه را بردارید. سپس PowerShell را با همان کاربر باز کنید و اجرا کنید:

```powershell
$ErrorActionPreference = 'Stop'
$setup = Join-Path $env:USERPROFILE 'Downloads\CallPopup-Setup-v2.4.0.exe'
if (-not (Test-Path -LiteralPath $setup -PathType Leaf)) {
    throw "فایل نصب پیدا نشد: $setup"
}
Start-Process -FilePath $setup -Verb RunAs
```

در پنجرهٔ نصب، درخواست UAC را تأیید کنید. آدرس HTTPS واقعی Issabel، داخلی تخصیص‌یافته و کلید همان دستگاه را وارد کنید و **Next → Install → Finish** را بزنید. حساب باید Administrator محلی ویندوز باشد؛ Domain Admin لازم نیست. IPهای نمونهٔ راهنما رزروشده و صرفاً مستنداتی هستند؛ آن‌ها را با آدرس واقعی خودتان جایگزین کنید.

### امکانات

- نمایش اعلان تماس برای تماس‌های مستقیم با داخلی و تماس‌های صف‌های Issabel.
- پشتیبانی از رویدادهای Busy Assistant.
- نصب خودکار سرویس ویندوزی و ارسال وضعیت سرویس هر ۶۰ ثانیه.
- برنامهٔ جداگانهٔ سینی ویندوز برای نمایش اعلان‌ها در نشست کاربر واردشده.
- محافظت از کلید اختصاصی هر دستگاه با Windows DPAPI.
- نصب‌کنندهٔ مرحله‌ای Inno Setup و گردش GitHub Actions برای ساخت و انتشار نصب‌کنندهٔ ویندوز و ZIP ایزابل با ارسال تگ نسخه.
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
