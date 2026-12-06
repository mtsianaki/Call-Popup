<?php
function _moduleContent(&$smarty, $module_name)
{
    header('Cache-Control: no-store, private');
    include_once "libs/paloSantoGrid.class.php";
    include_once "libs/paloSantoForm.class.php";
    include_once "libs/paloSantoConfig.class.php";
    require_once "libs/misc.lib.php";
    require_once "/var/www/html/modules/call_popup/lib/bootstrap.php";
    $page = isset($_GET['page']) ? trim((string)$_GET['page']) : 'dashboard';
    return cpRenderPage($page);
}
?>
