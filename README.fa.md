# Farzin Call Popup برای Issabel

![Call Popup for Issabel](assets/callpopup-banner.svg)

**اعلان تماس ویندوزی با پنل مرکزی Issabel، سرویس پایش وضعیت و نصب‌کنندهٔ مرحله‌ای ویندوز**

نسخهٔ پروژه: `2.4.0`

## نصب سریع

1. [`CallPopup-Issabel-v2.4.0.zip`](https://github.com/mtsianaki/Call-Popup/releases/download/v2.4.0/CallPopup-Issabel-v2.4.0.zip) را دانلود کنید و با WinSCP در مسیر `/root` سرور Issabel قرار دهید؛ سپس [راهنمای نصب Issabel](docs/INSTALL-ISSABEL.fa.md) را اجرا کنید.
2. در منوی **Call Popup** داخلی‌ها و کامپیوترها را همگام و ثبت کنید.
3. فایل [`CallPopup-Setup-v2.4.0.exe`](https://github.com/mtsianaki/Call-Popup/releases/download/v2.4.0/CallPopup-Setup-v2.4.0.exe) را از بخش **Releases** گیت‌هاب بگیرید. برای هر کامپیوتر، کلید همان دستگاه را در Issabel بسازید.
4. روی ویندوز نصب‌کننده را با **Run as administrator** اجرا کنید، آدرس API، داخلی و کلید همان کامپیوتر را وارد کنید و مراحل **Next → Install → Finish** را بروید.

راهنمای کامل ویندوز: [docs/INSTALL-WINDOWS.fa.md](docs/INSTALL-WINDOWS.fa.md)

## نصب بعد از دانلود فایل‌ها

### Issabel

فایل `CallPopup-Issabel-v2.4.0.zip` را با **WinSCP** از طریق **SFTP** به مسیر `/root` سرور Issabel کپی کنید. بعد با SSH و کاربر `root` وارد Issabel شوید و همهٔ دستورهای زیر را همان‌جا اجرا کنید:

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

اگر خروجی دستور آخر `active` بود، سرویس فعال است. این نصب‌کننده از فایل‌ها و پایگاه‌داده‌های Issabel نسخهٔ پشتیبان می‌گیرد؛ در صورت نمایش خطا نصب را با اجبار ادامه ندهید.

### ویندوز

فایل `CallPopup-Setup-v2.4.0.exe` را در پوشهٔ Downloads ویندوز ذخیره کنید. در پنل Issabel ابتدا داخلی‌ها را همگام کنید، کامپیوتر را ثبت و به داخلی واقعی تخصیص دهید، سپس کلید دستگاه را کپی کنید. در PowerShell معمولیِ همان کاربر اجرا کنید:

```powershell
$ErrorActionPreference = 'Stop'
$setup = Join-Path $env:USERPROFILE 'Downloads\CallPopup-Setup-v2.4.0.exe'
if (-not (Test-Path -LiteralPath $setup -PathType Leaf)) {
    throw "فایل نصب پیدا نشد: $setup"
}
Start-Process -FilePath $setup -Verb RunAs
```

درخواست UAC را تأیید کنید. در Setup آدرس HTTPS واقعی Issabel، داخلی تخصیص‌یافته و کلید همان کامپیوتر را وارد کنید و **Next → Install → Finish** را بزنید. نصب سرویس به Administrator محلی ویندوز نیاز دارد؛ Domain Admin لازم نیست. آدرس‌های IP نمونه در راهنما فقط برای مستندات هستند و باید با آدرس واقعی خودتان جایگزین شوند.

## امکانات

- اعلان تماس برای داخلی مقصد و اعضای صف‌های Issabel.
- پشتیبانی از رویدادهای Busy Assistant.
- سرویس ویندوزی با شروع خودکار و ارسال Heartbeat هر ۶۰ ثانیه.
- برنامهٔ سینی ویندوز برای نمایش پنجرهٔ تماس در نشست کاربر.
- کلید مستقل برای هر کامپیوتر؛ کلید در نصب‌کننده در تنظیمات ویندوز محافظت می‌شود.
- نصب‌کنندهٔ ویندوزی گرافیکی؛ سرویس را خودکار ایجاد و راه‌اندازی می‌کند.
- گردش خودکار ساخت نصب‌کنندهٔ ویندوز و ZIP ایزابل و انتشار هر دو در Release با برچسب Git مانند `v2.4.0`.
- نصب Issabel همراه پشتیبان‌گیری و بررسی پیش‌نیازها.

## پیش‌نیازهای ویندوز

- Windows 10 یا جدیدتر و .NET Framework 4.8.1.
- برای نصب سرویس، حساب اجراکننده باید **Administrator محلی همان کامپیوتر** باشد. عضو Domain Admin بودن لازم نیست.
- در نصب جدید، آدرس HTTPS پنل، داخلی تخصیص‌یافته و کلید دستگاه لازم است.

## راهنماها

- [نصب و ارتقای Issabel](docs/INSTALL-ISSABEL.fa.md)
- [نصب ویندوزی با Setup.exe](docs/INSTALL-WINDOWS.fa.md)
- [قرار دادن پروژه در GitHub و ساخت Release](docs/PUBLISH-GITHUB.fa.md)
- [README انگلیسی](README.md)

## ساختار پروژه

```text
server/                  پنل Issabel، API، پایگاه‌داده و سرویس AMI
client/CallPopup/        برنامهٔ ویندوز و اسکریپت ساخت
deployment/              استقرار مرکزی WinRM و نصب‌کنندهٔ ویندوز
integration/             patch پشتیبان‌دار Busy Assistant
docs/                    دستورهای نصب و انتشار
.github/workflows/       ساخت و انتشار Setup.exe و ZIP ایزابل از روی tag
```

## نکتهٔ امنیتی

کلید استقرار مرکزی، کلید دستگاه و رمز AMI را در GitHub قرار ندهید. نصاب Issabel رمز AMI را همان لحظه با مقدار تصادفی می‌سازد. کلید هر دستگاه را فقط برای همان کامپیوتر وارد کنید؛ تعویض کلید در پنل، کلید قبلی همان دستگاه را باطل می‌کند.

جزئیات سازگاری و رفع اشکال در راهنماهای نصب آمده است.
