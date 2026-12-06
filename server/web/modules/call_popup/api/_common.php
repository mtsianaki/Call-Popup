<?php
define('CALL_POPUP_DB', '/opt/call-popup/data/call-popup.sqlite3');
header('Content-Type: application/json; charset=utf-8');
header('Cache-Control: no-store, private');
header('X-Content-Type-Options: nosniff');

function cpApiReply($code, $body)
{
    http_response_code($code);
    echo json_encode($body, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    exit;
}

function cpApiDb()
{
    static $db = null;
    if ($db instanceof SQLite3) return $db;
    $db = new SQLite3(CALL_POPUP_DB);
    $db->busyTimeout(8000);
    $db->exec('PRAGMA foreign_keys=ON');
    return $db;
}

function cpApiHeader($name)
{
    $key = 'HTTP_'.strtoupper(str_replace('-','_',$name));
    if (isset($_SERVER[$key])) return trim((string)$_SERVER[$key]);
    if (isset($_SERVER['REDIRECT_HTTP_AUTHORIZATION']) && $name==='Authorization') return trim((string)$_SERVER['REDIRECT_HTTP_AUTHORIZATION']);
    if (function_exists('getallheaders')) {
        foreach (getallheaders() as $k=>$v) if (strcasecmp($k,$name)===0) return trim((string)$v);
    }
    return '';
}

function cpApiDevice($kind='client')
{
    $header=cpApiHeader('Authorization');
    if (!preg_match('/^Bearer\s+([a-f0-9]{64})$/i',$header,$m)) cpApiReply(401,array('error'=>'unauthorized'));
    $provided=hash('sha256',strtolower($m[1]));
    $st=cpApiDb()->prepare('SELECT d.*,e.enabled AS extension_enabled,e.present,dt.token_hash AS deployment_token_hash FROM devices d JOIN extensions e ON e.extension=d.extension LEFT JOIN device_deployment_tokens dt ON dt.device_id=d.id WHERE (d.token_hash=:hash OR dt.token_hash=:hash) AND d.active=1 LIMIT 1');
    $st->bindValue(':hash',$provided,SQLITE3_TEXT);
    $device=$st->execute()->fetchArray(SQLITE3_ASSOC);
    $tokenMatches = $device && (hash_equals((string)$device['token_hash'],$provided) || (!empty($device['deployment_token_hash']) && hash_equals((string)$device['deployment_token_hash'],$provided)));
    if (!$device || !(int)$device['extension_enabled'] || !(int)$device['present'] || !$tokenMatches) cpApiReply(401,array('error'=>'unauthorized'));
    $remote=isset($_SERVER['REMOTE_ADDR'])?trim((string)$_SERVER['REMOTE_ADDR']):'';
    if (strpos($remote,'::ffff:')===0) $remote=substr($remote,7);
    if ($remote==='' || !hash_equals((string)$device['ip_address'],$remote)) cpApiReply(403,array('error'=>'device_ip_mismatch'));
    if ($kind === 'service') {
        $touch=cpApiDb()->prepare("UPDATE devices SET service_seen_at=datetime('now') WHERE id=:id");
    } elseif ($kind !== 'validate') {
        // Client polling is frequent; persist its heartbeat at most once every 30 seconds.
        $touch=cpApiDb()->prepare("UPDATE devices SET last_seen_at=datetime('now') WHERE id=:id AND (last_seen_at='' OR last_seen_at < datetime('now','-30 seconds'))");
    }
    if (isset($touch)) {
        $touch->bindValue(':id',(int)$device['id'],SQLITE3_INTEGER);
        $touch->execute();
    }
    return $device;
}
?>
