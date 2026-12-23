<?php

/**
 * @file
 * Short description.
 * 
 * Long description.
 * 
 * @package FileZ
 */

/**
 * Description of Fz_UploadMonitor_ProgressUpload
 *
 * @author Arnaud Didry <arnaud.didry@univ-avignon.fr>
 */
class Fz_UploadMonitor_ProgressUpload implements Fz_UploadMonitor {

    function isInstalled () {
        return function_exists ('uploadprogress_get_info');
    }

    function getProgress ($uploadId) {
        $progress = uploadprogress_get_info ($uploadId);

        if (! is_array ($progress))
            return null;

        $total   = $progress ['bytes_total'];
        $current = $progress ['bytes_uploaded'];

        // uploadprogress 2.0.2 wraps its byte counter on a signed 32-bit
        // int past 2 GiB: clamp the value instead of returning an absurd
        // percentage, and report completion so the JS stops polling.
        if ($current > $total)
            $current = $total;

        return array ('total'   => $total,
                      'current' => $current,
                      'done'    => ($current >= $total) ? 1 : 0);
    }

    public function getUploadIdName () {
        return 'UPLOAD_IDENTIFIER';
    }
}
