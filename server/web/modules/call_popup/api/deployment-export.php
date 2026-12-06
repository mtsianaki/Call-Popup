<?php
require_once __DIR__.'/_common.php';

if ($_SERVER['REQUEST_METHOD'] !== 'POST') cpApiReply(405,array('error'=>'method_not_allowed'));
$https = !empty($_SERVER['HTTPS']) && strtolower((string)$_SERVER['HTTPS']) !== 'off';
if (!$https) cpApiReply(400,array('error'=>'https_required'));

$header=cpApiHeader('Authorization');
if (!preg_match('/^Bearer\s+([a-f0-9]{64})$/i',$header,$m)) cpApiReply(401,array('error'=>'unauthorized'));
$deploymentKey=strtolower($m[1]);
$st=cpApiDb()->prepare("SELECT value FROM settings WHERE key='deployment_key_hash' LIMIT 1");
$row=$st->execute()->fetchArray(SQLITE3_ASSOC);
$storedHash=$row ? (string)$row['value'] : '';
if ($storedHash==='' || !hash_equals($storedHash,hash('sha256',$deploymentKey))) cpApiReply(401,array('error'=>'unauthorized'));

$raw=file_get_contents('php://input');
$request=json_decode($raw,true);
if (!is_array($request) || !isset($request['ips']) || !is_array($request['ips']) || count($request['ips'])<1 || count($request['ips'])>128) {
    cpApiReply(400,array('error'=>'invalid_ip_list'));
}
$provision=isset($request['provision']) && $request['provision']===true;
$ips=array();
foreach($request['ips'] as $ip) {
    if (!is_string($ip) || !filter_var($ip,FILTER_VALIDATE_IP,FILTER_FLAG_IPV4)) cpApiReply(400,array('error'=>'invalid_ip_list'));
    $ips[$ip]=true;
}

$db=cpApiDb();
$list=null;
$upsert=null;
if($provision) {
    $db->exec('BEGIN IMMEDIATE');
    $upsert=$db->prepare("INSERT INTO device_deployment_tokens(device_id,token_hash,created_at) VALUES(:id,:hash,datetime('now')) ON CONFLICT(device_id) DO UPDATE SET token_hash=excluded.token_hash,created_at=datetime('now')");
}
$list=$db->query("SELECT d.id,d.extension,d.owner_name,d.computer_name,d.ip_address,e.display_name,e.pbx_name FROM devices d JOIN extensions e ON e.extension=d.extension WHERE d.active=1 AND e.enabled=1 AND e.present=1 ORDER BY d.ip_address,d.extension");
$devices=array();
try {
    while($device=$list->fetchArray(SQLITE3_ASSOC)) {
        $ip=(string)$device['ip_address'];
        if (!isset($ips[$ip])) continue;
        $entry=array(
            'extension'=>(string)$device['extension'],
            'owner_name'=>(string)$device['owner_name'],
            'computer_name'=>(string)$device['computer_name'],
            'ip_address'=>$ip,
            'display_name'=>(string)($device['display_name']?:$device['pbx_name'])
        );
        if($provision) {
            $identity="CallPopup/client-v1\n".(string)$device['extension']."\n".(string)$device['computer_name']."\n".$ip;
            $token=hash_hmac('sha256',$identity,$deploymentKey);
            $upsert->bindValue(':id',(int)$device['id'],SQLITE3_INTEGER);
            $upsert->bindValue(':hash',hash('sha256',$token),SQLITE3_TEXT);
            if (!$upsert->execute()) throw new RuntimeException('token_store_failed');
            $upsert->reset();
            $entry['token']=$token;
        }
        $devices[]=$entry;
    }
    if($provision) $db->exec('COMMIT');
} catch (Exception $e) {
    if($provision) $db->exec('ROLLBACK');
    cpApiReply(500,array('error'=>'export_failed'));
}
cpApiReply(200,array('devices'=>$devices,'provisioned'=>$provision));
?>
