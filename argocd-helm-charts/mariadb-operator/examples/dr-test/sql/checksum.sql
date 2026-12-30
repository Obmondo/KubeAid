-- Read-only. Replace __DBS__ with a quoted database list, for example 'drtest_main','drtest_feed'.

SET SESSION group_concat_max_len = 16777216;

SELECT 'schema', t.table_schema, t.table_name, MD5(CONCAT_WS('#',
         t.engine, t.table_collation,
         (SELECT GROUP_CONCAT(CONCAT_WS(':', c.column_name, c.column_type, c.is_nullable,
                                        IFNULL(c.column_default, '~'), c.extra, IFNULL(c.collation_name, '~'),
                                        IFNULL(c.generation_expression, '~'))
                              ORDER BY c.ordinal_position SEPARATOR ',')
            FROM information_schema.columns c
           WHERE c.table_schema = t.table_schema AND c.table_name = t.table_name),
         (SELECT IFNULL(GROUP_CONCAT(CONCAT_WS(':', s.index_name, s.non_unique, s.seq_in_index, s.column_name, IFNULL(s.sub_part, '~'))
                                     ORDER BY s.index_name, s.seq_in_index SEPARATOR ','), '~')
            FROM information_schema.statistics s
           WHERE s.table_schema = t.table_schema AND s.table_name = t.table_name),
         (SELECT IFNULL(GROUP_CONCAT(CONCAT_WS(':', k.constraint_name, k.column_name, IFNULL(k.referenced_table_name, '~'),
                                               IFNULL(k.referenced_column_name, '~'))
                                     ORDER BY k.constraint_name, k.ordinal_position SEPARATOR ','), '~')
            FROM information_schema.key_column_usage k
           WHERE k.table_schema = t.table_schema AND k.table_name = t.table_name),
         (SELECT IFNULL(GROUP_CONCAT(CONCAT_WS(':', r.constraint_name, r.unique_constraint_name, r.match_option, r.update_rule,
                                               r.delete_rule, r.referenced_table_name)
                                     ORDER BY r.constraint_name SEPARATOR ','), '~')
            FROM information_schema.referential_constraints r
           WHERE r.constraint_schema = t.table_schema AND r.table_name = t.table_name),
         (SELECT IFNULL(GROUP_CONCAT(CONCAT_WS(':', cc.constraint_name, cc.level, cc.check_clause)
                                     ORDER BY cc.constraint_name SEPARATOR ','), '~')
            FROM information_schema.check_constraints cc
           WHERE cc.constraint_schema = t.table_schema AND cc.table_name = t.table_name)))
  FROM information_schema.tables t
 WHERE t.table_schema IN (__DBS__) AND t.table_type = 'BASE TABLE'
 ORDER BY 2, 3;

SELECT 'autoinc', table_schema, table_name, IFNULL(auto_increment, '~')
  FROM information_schema.tables
 WHERE table_schema IN (__DBS__) AND table_type = 'BASE TABLE'
 ORDER BY 2, 3;

SELECT 'view', table_schema, table_name, MD5(CONCAT_WS('#', view_definition, definer, security_type))
  FROM information_schema.views WHERE table_schema IN (__DBS__)
UNION ALL
SELECT 'routine', routine_schema, CONCAT(routine_type, ':', routine_name),
       MD5(CONCAT_WS('#', routine_definition, definer, is_deterministic, sql_data_access, IFNULL(dtd_identifier, '~'),
           (SELECT IFNULL(GROUP_CONCAT(CONCAT_WS(':', p.parameter_mode, p.parameter_name, p.dtd_identifier)
                                       ORDER BY p.ordinal_position), '~')
              FROM information_schema.parameters p
             WHERE p.specific_schema = r.routine_schema AND p.specific_name = r.specific_name)))
  FROM information_schema.routines r WHERE routine_schema IN (__DBS__)
UNION ALL
SELECT 'trigger', trigger_schema, trigger_name,
       MD5(CONCAT_WS('#', event_object_table, action_timing, event_manipulation, action_statement, definer))
  FROM information_schema.triggers WHERE trigger_schema IN (__DBS__)
UNION ALL
-- The event status is left out: replicas report SLAVESIDE_DISABLED for every event.
SELECT 'event', event_schema, event_name,
       MD5(CONCAT_WS('#', event_definition, definer, interval_value, interval_field, starts))
  FROM information_schema.events WHERE event_schema IN (__DBS__)
ORDER BY 1, 2, 3;

SELECT 'gen', t.table_schema, t.table_name, CONCAT(
         'SELECT ''data'',', QUOTE(t.table_schema), ',', QUOTE(t.table_name),
         ',COUNT(*),COALESCE(SUM(CRC32(r)),0),COALESCE(BIT_XOR(CAST(CONV(LEFT(MD5(r),16),16,10) AS UNSIGNED)),0)',
         ' FROM (SELECT CONCAT_WS(''|'',',
         GROUP_CONCAT(CONCAT('COALESCE(CONCAT(''='',`', REPLACE(c.column_name, '`', '``'), '`),''<NULL>'')')
                      ORDER BY c.ordinal_position SEPARATOR ','),
         ') AS r FROM `', t.table_schema, '`.`', t.table_name, '`) x;')
  FROM information_schema.tables t
  JOIN information_schema.columns c ON c.table_schema = t.table_schema AND c.table_name = t.table_name
 WHERE t.table_schema IN (__DBS__) AND t.table_type = 'BASE TABLE'
 GROUP BY t.table_schema, t.table_name
 ORDER BY 2, 3;
