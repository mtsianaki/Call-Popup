<?php
function cpPageDashboard()
{
    $db = cpDb();
    $total = (int)$db->querySingle('SELECT COUNT(*) FROM extensions WHERE present=1');
    $mapped = (int)$db->querySingle('SELECT COUNT(*) FROM devices d JOIN extensions e ON e.extension=d.extension WHERE d.active=1 AND e.enabled=1 AND e.present=1');
    $serviceOnline = (int)$db->querySingle("SELECT COUNT(*) FROM devices WHERE active=1 AND service_seen_at >= datetime('now','-3 minutes')");
    $clientConnected = (int)$db->querySingle("SELECT COUNT(*) FROM devices WHERE active=1 AND last_seen_at >= datetime('now','-2 minutes')");
    $uiRunning = (int)$db->querySingle("SELECT COUNT(*) FROM devices WHERE active=1 AND service_seen_at >= datetime('now','-3 minutes') AND service_ui_running=1");
    $queues = (int)$db->querySingle('SELECT COUNT(*) FROM queues WHERE enabled=1');
    $ami = cpDb()->querySingle("SELECT value FROM service_status WHERE key='ami_connected'") === '1';
    $lastEvent = cpDb()->querySingle("SELECT value FROM service_status WHERE key='last_event_at'") ?: '—';
    $lastSync = cpDb()->querySingle("SELECT value FROM service_status WHERE key='last_extension_sync'") ?: '—';
    $queueSync = cpDb()->querySingle("SELECT value FROM service_status WHERE key='last_queue_sync'") ?: '—';
    $queueError = cpDb()->querySingle("SELECT value FROM service_status WHERE key='queue_sync_error'") ?: '';

    $body = '<div class="cp-grid">';
    foreach (array('داخلی‌های موجود'=>$total,'کامپیوترهای تخصیص‌یافته'=>$mapped,'سرویس ویندوز آنلاین'=>$serviceOnline,'برنامهٔ کاربر متصل به پنل'=>$clientConnected,'برنامهٔ دسکتاپ در حال اجرا'=>$uiRunning,'صف‌های شناسایی‌شده'=>$queues) as $label=>$value) {
        $body .= '<div class="cp-card"><div class="cp-muted">'.cpH($label).'</div><div class="cp-num">'.cpH($value).'</div></div>';
    }
    $body .= '</div><div class="cp-card"><b>ارتباط با Asterisk AMI:</b> '.($ami?'<span class="cp-badge on">وصل</span>':'<span class="cp-badge off">قطع</span>').
        '<br><br><b>آخرین رویداد تماس:</b> <span class="cp-ltr">'.cpH($lastEvent).'</span>'.
        '<br><b>آخرین همگام‌سازی داخلی‌ها:</b> <span class="cp-ltr">'.cpH($lastSync).'</span>'.
        '<br><b>آخرین خواندن صف‌ها:</b> <span class="cp-ltr">'.cpH($queueSync).'</span>'.
        ($queueError?'<br><span class="cp-badge off">خطای خواندن صف‌ها: '.cpH($queueError).'</span>':'').'</div>';
    $body .= '<div class="cp-card"><b>وضعیت کامپیوترها:</b> سرویس هر ۶۰ ثانیه گزارش می‌دهد؛ پس از ۳ دقیقه بی‌گزارشی، سرویس قطع یا کامپیوتر از دسترس خارج تلقی می‌شود. وضعیت اجرای برنامهٔ دسکتاپ و ارتباط خود برنامه با پنل جداگانه محاسبه می‌شود.<br><br><b>جریان اعلان:</b> رویداد زنگ‌خوردن برای کامپیوتر همان داخلی ارسال می‌شود. در صف‌های عادی، اعلان به اعضای صف می‌رسد؛ صف بیزی اسیستانت از نام صف <span class="cp-ltr">9 + داخلی</span> تشخیص داده می‌شود.</div>';
    $statusLabels = array(
        'ringing'=>'در حال زنگ‌خوردن','queue_join'=>'ورود به صف Issabel','queue_abandoned'=>'قطع تماس در صف Issabel',
        'busy_queue_join'=>'انتظار در صف Busy Assistant','busy_queue_abandoned'=>'قطع تماس در صف Busy Assistant',
        'busy_queue_timeout'=>'پایان مهلت صف Busy Assistant','busy_no_key'=>'کلید ۱ زده نشد','busy_caller_hangup'=>'قطع تماس حین پیام اشغال',
        'missed_busy'=>'داخلی اشغال بود','missed_no_answer'=>'پاسخ داده نشد','queue_timeout'=>'پایان مهلت صف'
    );
    $rs = $db->query('SELECT id,extension,status,caller_number,caller_name,queue_name,created_at FROM call_events ORDER BY id DESC LIMIT 20');
    $body .= '<h3>آخرین رویدادها</h3><table class="cp-table"><tr><th>زمان</th><th>داخلی مقصد</th><th>تماس‌گیرنده</th><th>وضعیت</th><th>صف</th></tr>';
    while ($r = $rs->fetchArray(SQLITE3_ASSOC)) {
        $statusLabel = isset($statusLabels[$r['status']]) ? $statusLabels[$r['status']] : $r['status'];
        $body .= '<tr><td class="cp-ltr">'.cpH($r['created_at']).'</td><td>'.cpH($r['extension']).'</td><td>'.cpH(trim($r['caller_name'].' '.$r['caller_number'])).'</td><td>'.cpH($statusLabel).'</td><td class="cp-ltr">'.cpH($r['queue_name']).'</td></tr>';
    }
    $body .= '</table>';
    return cpLayout('داشبورد Call Popup',$body,'dashboard');
}
?>
