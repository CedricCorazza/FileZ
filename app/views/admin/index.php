<h2><?php echo __('Tableau de bord admininistrateur') ?></h2>

<?php echo __r('%NumberOfUsers% utilisateurs</a> et %NumberOfFiles% fichiers</a>.', array(
    'NumberOfUsers'=>'<a href="'.url_for ('admin/users').'">'.$numberOfUsers,
    'NumberOfFiles'=>'<a href="'.url_for ('admin/files').'">'.$numberOfFiles )) ?> (<?php echo $totalDiskSpace ?>).
