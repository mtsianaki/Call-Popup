<?php
if (!defined('CALL_POPUP_DB')) define('CALL_POPUP_DB', '/opt/call-popup/data/call-popup.sqlite3');

function cpDb()
{
    static $db = null;
    if ($db instanceof SQLite3) return $db;
    $db = new SQLite3(CALL_POPUP_DB);
    $db->busyTimeout(8000);
    $db->exec('PRAGMA foreign_keys=ON');
    return $db;
}

function cpH($value) { return htmlspecialchars((string)$value, ENT_QUOTES, 'UTF-8'); }
function cpPost($key, $default='') { return isset($_POST[$key]) ? trim((string)$_POST[$key]) : $default; }
function cpBool($key) { return isset($_POST[$key]) ? 1 : 0; }
function cpLimitText($value,$length) { $value=(string)$value; return function_exists('mb_substr')?mb_substr($value,0,$length,'UTF-8'):substr($value,0,$length); }

function cpStartSession()
{
    if (session_status() === PHP_SESSION_NONE) @session_start();
}

function cpCsrfToken()
{
    cpStartSession();
    if (empty($_SESSION['call_popup_csrf'])) $_SESSION['call_popup_csrf'] = bin2hex(random_bytes(32));
    return $_SESSION['call_popup_csrf'];
}

function cpCsrfValid()
{
    cpStartSession();
    $submitted = isset($_POST['csrf_token']) ? (string)$_POST['csrf_token'] : '';
    return isset($_SESSION['call_popup_csrf']) && $submitted !== '' && hash_equals($_SESSION['call_popup_csrf'], $submitted);
}

function cpCsrfField()
{
    return '<input type="hidden" name="csrf_token" value="'.cpH(cpCsrfToken()).'">';
}

function cpSetting($key, $default='')
{
    $st = cpDb()->prepare('SELECT value FROM settings WHERE key=:key LIMIT 1');
    $st->bindValue(':key', $key, SQLITE3_TEXT);
    $row = $st->execute()->fetchArray(SQLITE3_ASSOC);
    return $row ? (string)$row['value'] : $default;
}

function cpSetSetting($key, $value)
{
    $st = cpDb()->prepare("INSERT INTO settings(key,value,updated_at) VALUES(:key,:value,datetime('now')) ON CONFLICT(key) DO UPDATE SET value=excluded.value,updated_at=excluded.updated_at");
    $st->bindValue(':key', $key, SQLITE3_TEXT);
    $st->bindValue(':value', (string)$value, SQLITE3_TEXT);
    return (bool)$st->execute();
}

function cpFlash($message, $type='ok')
{
    return '<div class="cp-flash cp-'.cpH($type).'">'.cpH($message).'</div>';
}

function cpPageUrl($page)
{
    return 'index.php?menu=call_popup&page='.rawurlencode($page);
}

function cpLayout($title, $body, $activePage)
{
    $pages = array('dashboard'=>'داشبورد','extensions'=>'داخلی‌ها','devices'=>'کامپیوترها','queues'=>'صف‌ها','settings'=>'تنظیمات');
    $css = '<style>
    .cp{font:14px Tahoma,Arial,sans-serif;direction:rtl;text-align:right;color:#20242b;padding:8px 10px 24px}
    .cp h2{margin:8px 0 16px;font-size:22px}.cp a{color:#1557a0;text-decoration:none}
    .cp-nav{display:flex;flex-wrap:wrap;gap:7px;margin:10px 0 18px}.cp-nav a{background:#edf1f5;border-radius:5px;padding:8px 12px}.cp-nav a.active{background:#265f9e;color:#fff}
    .cp-grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(170px,1fr));gap:12px;margin:12px 0 18px}
    .cp-card,.cp-form{background:#fff;border:1px solid #dfe3e8;border-radius:8px;padding:15px;margin:10px 0;box-shadow:0 1px 2px rgba(0,0,0,.03)}
    .cp-muted{color:#68717d;font-size:12px}.cp-num{font-size:27px;font-weight:bold;margin-top:8px}
    .cp-table{width:100%;border-collapse:collapse;background:#fff;border:1px solid #dfe3e8}.cp-table th,.cp-table td{border-bottom:1px solid #e8ebef;padding:9px 8px;text-align:right;vertical-align:middle}.cp-table th{background:#f4f6f8}.cp-table tr:hover td{background:#fafbfd}
    .cp-row{display:flex;flex-wrap:wrap;gap:12px;margin-bottom:10px}.cp-field{min-width:180px;flex:1}.cp-field label{display:block;font-weight:bold;margin-bottom:5px}.cp input[type=text],.cp input[type=password],.cp input[type=number],.cp select{width:100%;box-sizing:border-box;border:1px solid #cbd2da;border-radius:4px;padding:8px;background:#fff}.cp-btn{display:inline-block;border:0;border-radius:4px;padding:8px 13px;background:#265f9e;color:#fff!important;cursor:pointer;margin:2px}.cp-btn.good{background:#277b45}.cp-btn.danger{background:#a83232}.cp-btn.secondary{background:#68717d}.cp-badge{display:inline-block;padding:3px 8px;border-radius:12px;background:#eef2f6;font-size:11px}.cp-badge.on{background:#e4f5e9;color:#176132}.cp-badge.off{background:#f7e8e8;color:#8e2525}.cp-flash{padding:10px 12px;border-radius:5px;margin:8px 0 14px}.cp-ok{background:#e8f6ed;color:#176132}.cp-err{background:#fdecec;color:#8e2525}.cp-warn{background:#fff5da;color:#755a14}.cp-ltr{direction:ltr;text-align:left}.cp-inline{display:inline}
    </style>';
    $nav = '<nav class="cp-nav">';
    foreach ($pages as $key=>$label) $nav .= '<a class="'.($activePage===$key?'active':'').'" href="'.cpH(cpPageUrl($key)).'">'.cpH($label).'</a>';
    $nav .= '</nav>';
    return $css.'<div class="cp"><h2>'.cpH($title).'</h2>'.$nav.$body.'</div>';
}

function cpRenderPage($page)
{
    $allowed = array('dashboard','extensions','devices','queues','settings');
    if (!in_array($page, $allowed, true)) $page = 'dashboard';
    $file = __DIR__.'/../pages/'.$page.'.php';
    if (!is_file($file)) return cpLayout('Call Popup', cpFlash('صفحه پیدا نشد.','err'), 'dashboard');
    require_once $file;
    $handler = 'cpPage'.ucfirst($page);
    if (!function_exists($handler)) return cpLayout('Call Popup', cpFlash('پردازشگر صفحه پیدا نشد.','err'), 'dashboard');
    return $handler();
}
?>
