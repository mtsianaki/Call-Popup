<?php
function cpPageDevices()
{
    $db = cpDb();
    $message = '';
    $newToken = '';
    if ($_SERVER['REQUEST_METHOD'] === 'POST') {
        if (!cpCsrfValid()) $message = cpFlash('درخواست منقضی یا نامعتبر است؛ صفحه را تازه‌سازی کنید.','err');
        else {
            $action = cpPost('action');
            if ($action === 'save_device') {
                $extension = cpPost('extension');
                $owner = cpLimitText(cpPost('owner_name'),100);
                $computer = cpLimitText(cpPost('computer_name'),100);
                $ip = cpPost('ip_address');
                $active = cpBool('active');
                if (!filter_var($ip,FILTER_VALIDATE_IP)) $message = cpFlash('IP کامپیوتر معتبر نیست.','err');
                else {
                    $check = $db->prepare('SELECT 1 FROM extensions WHERE extension=:ext AND present=1 LIMIT 1');
                    $check->bindValue(':ext',$extension,SQLITE3_TEXT);
                    if (!$check->execute()->fetchArray(SQLITE3_ASSOC)) $message = cpFlash('ابتدا داخلی را از Issabel همگام‌سازی کنید.','err');
                    else {
                        $existing=$db->prepare('SELECT id FROM devices WHERE extension=:ext LIMIT 1');
                        $existing->bindValue(':ext',$extension,SQLITE3_TEXT);
                        $existingRow=$existing->execute()->fetchArray(SQLITE3_ASSOC);
                        if ($existingRow) {
                            $st=$db->prepare("UPDATE devices SET owner_name=:owner,computer_name=:computer,ip_address=:ip,active=:active,updated_at=datetime('now') WHERE extension=:ext");
                            $st->bindValue(':owner',$owner,SQLITE3_TEXT); $st->bindValue(':computer',$computer,SQLITE3_TEXT);
                            $st->bindValue(':ip',$ip,SQLITE3_TEXT); $st->bindValue(':active',$active,SQLITE3_INTEGER);
                            $st->bindValue(':ext',$extension,SQLITE3_TEXT);
                            $message=$st->execute()?cpFlash('اطلاعات تخصیص به‌روزرسانی شد؛ کلید قبلی معتبر ماند.'):
                                cpFlash('به‌روزرسانی کامپیوتر ناموفق بود.','err');
                        } else {
                            $token=bin2hex(random_bytes(32));
                            $st=$db->prepare("INSERT INTO devices(extension,owner_name,computer_name,ip_address,token_hash,active,created_at,updated_at) VALUES(:ext,:owner,:computer,:ip,:hash,:active,datetime('now'),datetime('now'))");
                            $st->bindValue(':ext',$extension,SQLITE3_TEXT); $st->bindValue(':owner',$owner,SQLITE3_TEXT);
                            $st->bindValue(':computer',$computer,SQLITE3_TEXT); $st->bindValue(':ip',$ip,SQLITE3_TEXT);
                            $st->bindValue(':hash',hash('sha256',$token),SQLITE3_TEXT); $st->bindValue(':active',$active,SQLITE3_INTEGER);
                            if ($st->execute()) { $newToken=$token; $message=cpFlash('کامپیوتر ذخیره شد. کلید فقط همین یک‌بار نمایش داده می‌شود.'); }
                            else $message=cpFlash('ذخیره کامپیوتر ناموفق بود.','err');
                        }
                    }
                }
            } elseif ($action === 'rotate') {
                $id = (int)cpPost('id');
                $token = bin2hex(random_bytes(32));
                $st = $db->prepare("UPDATE devices SET token_hash=:hash,updated_at=datetime('now') WHERE id=:id");
                $st->bindValue(':hash',hash('sha256',$token),SQLITE3_TEXT);
                $st->bindValue(':id',$id,SQLITE3_INTEGER);
                $st->execute();
                if ($db->changes()) { $newToken=$token; $message=cpFlash('کلید جدید ساخته شد؛ کلید قبلی دیگر معتبر نیست.'); }
                else $message=cpFlash('کامپیوتر پیدا نشد.','err');
            } elseif ($action === 'delete') {
                $st=$db->prepare('DELETE FROM devices WHERE id=:id');
                $st->bindValue(':id',(int)cpPost('id'),SQLITE3_INTEGER);
                $st->execute();
                $message=cpFlash('تخصیص کامپیوتر حذف شد.');
            }
        }
    }
    $body=$message;
    if ($newToken !== '') {
        $body .= '<div class="cp-form cp-warn"><b>کلید اتصال کامپیوتر</b><p>این مقدار را فقط در برنامهٔ CallPopup همان کامپیوتر وارد کنید. پنل آن را ذخیره نمی‌کند.</p><input class="cp-ltr" type="text" readonly value="'.cpH($newToken).'"></div>';
    }
    $exts=$db->query('SELECT extension,display_name,pbx_name FROM extensions WHERE present=1 ORDER BY extension');
    $options='';
    while($e=$exts->fetchArray(SQLITE3_ASSOC)) $options.='<option value="'.cpH($e['extension']).'">'.cpH($e['extension'].' — '.($e['display_name']?:$e['pbx_name'])).'</option>';
    $body .= '<div class="cp-form"><h3>تخصیص کامپیوتر به داخلی</h3><form method="post">'.cpCsrfField().'<input type="hidden" name="action" value="save_device"><div class="cp-row"><div class="cp-field"><label>داخلی</label><select name="extension" required>'.$options.'</select></div><div class="cp-field"><label>نام کاربر</label><input type="text" name="owner_name" maxlength="100"></div><div class="cp-field"><label>نام کامپیوتر</label><input type="text" name="computer_name" maxlength="100" required></div><div class="cp-field"><label>IP کامپیوتر</label><input type="text" name="ip_address" class="cp-ltr" maxlength="45" required></div></div><label><input type="checkbox" name="active" checked> اعلان برای این کامپیوتر فعال باشد</label><br><br><button class="cp-btn good" type="submit">ذخیره تخصیص</button></form></div>';
    $body .= '<table class="cp-table"><tr><th>داخلی</th><th>کاربر</th><th>کامپیوتر / IP</th><th>وضعیت سرویس و برنامه</th><th>آخرین گزارش سرویس</th><th>آخرین ارتباط برنامه</th><th>عملیات</th></tr>';
    $rs=$db->query('SELECT d.*,e.display_name,e.pbx_name FROM devices d JOIN extensions e ON e.extension=d.extension ORDER BY d.extension');
    while($r=$rs->fetchArray(SQLITE3_ASSOC)) {
        $serviceReported = !empty($r['service_seen_at']);
        $serviceOnline = $serviceReported && strtotime($r['service_seen_at'].' UTC') >= time()-180;
        $clientConnected = !empty($r['last_seen_at']) && strtotime($r['last_seen_at'].' UTC') >= time()-120;
        $serviceBadge = $serviceOnline ? '<span class="cp-badge on">سرویس آنلاین</span>' :
            ($serviceReported ? '<span class="cp-badge off">گزارش سرویس قدیمی</span>' : '<span class="cp-badge off">سرویس هنوز گزارش نداده</span>');
        if ($clientConnected) {
            $appBadge = '<span class="cp-badge on">برنامه به پنل وصل است</span>';
        } elseif ($serviceOnline && (int)$r['service_ui_running']) {
            $appBadge = '<span class="cp-badge on">برنامهٔ دسکتاپ اجراست</span>';
        } elseif ($serviceOnline) {
            $appBadge = '<span class="cp-badge off">برنامهٔ دسکتاپ اجرا نیست</span>';
        } else {
            $appBadge = '<span class="cp-badge off">وضعیت برنامه نامشخص</span>';
        }
        $reportedName = trim((string)$r['service_computer_name']);
        $nameWarning = $reportedName !== '' && strcasecmp($reportedName,(string)$r['computer_name']) !== 0
            ? '<br><span class="cp-badge off">نام ویندوز: '.cpH($reportedName).'</span>' : '';
        $body.='<tr><td class="cp-ltr">'.cpH($r['extension']).'<br>'.cpH($r['display_name']?:$r['pbx_name']).'</td><td>'.cpH($r['owner_name']).'</td><td>'.cpH($r['computer_name']).$nameWarning.'<br><span class="cp-ltr">'.cpH($r['ip_address']).'</span></td><td>'.((int)$r['active']?'<span class="cp-badge on">فعال</span>':'<span class="cp-badge off">غیرفعال</span>').'<br>'.$serviceBadge.'<br>'.$appBadge.($clientConnected?'<br><span class="cp-badge on">ارتباط API برقرار</span>':'<br><span class="cp-badge off">ارتباط API قدیمی</span>').'</td><td class="cp-ltr">'.cpH($r['service_seen_at']?:'—').($r['service_version']?'<br>v'.cpH($r['service_version']):'').($r['service_error']?'<br><span class="cp-badge off">'.cpH($r['service_error']).'</span>':'').'</td><td class="cp-ltr">'.cpH($r['last_seen_at']?:'—').'</td><td class="cp-actions"><form method="post" class="cp-inline">'.cpCsrfField().'<input type="hidden" name="action" value="rotate"><input type="hidden" name="id" value="'.(int)$r['id'].'"><button class="cp-btn" type="submit">تعویض کلید</button></form><form method="post" class="cp-inline" onsubmit="return confirm(\'تخصیص این کامپیوتر حذف شود؟\')">'.cpCsrfField().'<input type="hidden" name="action" value="delete"><input type="hidden" name="id" value="'.(int)$r['id'].'"><button class="cp-btn danger" type="submit">حذف</button></form></td></tr>';
    }
    $body.='</table><p class="cp-muted">سرویس هر ۶۰ ثانیه Heartbeat می‌فرستد؛ سه دقیقه بی‌گزارشی به‌صورت «گزارش سرویس قدیمی» نمایش داده می‌شود. «برنامهٔ دسکتاپ اجرا نیست» یعنی سرویس فعال است اما CallPopup در نشست کاربر باز نیست. IP اتصال کلاینت هم با IP ثبت‌شده تطبیق داده می‌شود.</p>';
    return cpLayout('مدیریت کامپیوترها',$body,'devices');
}
?>
