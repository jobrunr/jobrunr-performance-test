# sourced by run-cluster.sh: MySQL on EC2 or RDS (db_engine=mysql)

DATASTORE=MySQLExternalDataStore
DB_PORT=3306
DB_JDBC_URL="jdbc:mysql://$DB_HOST:$DB_PORT/jobrunr_perf"
DB_CLIENT_IMAGE=mysql:8.4.10
MYSQL_EXTRA_ARGS="$(tf_out mysql_extra_args)"
MYSQL="docker run --rm -i --network host -e MYSQL_PWD=$DB_PASSWORD $DB_CLIENT_IMAGE mysql -h $DB_HOST -u jobrunr"

db_check() {
  if [ -n "${PG_SETTINGS:-}" ] || diagnostics_on; then
    log "PG_SETTINGS and DIAGNOSTICS=true need db_engine=postgres"
    return 1
  fi
}

# db_configure: during its initialization MySQL only listens on its socket
db_configure() {
  log "Waiting for MySQL"
  local command_id
  command_id=$(send_command "for i in \$(seq 300); do timeout 1 bash -c '</dev/tcp/$DB_HOST/$DB_PORT' 2>/dev/null && exit 0; sleep 1; done
echo 'MySQL did not start; on db_type=ec2, see: docker logs mysql on the DB machine' >&2
exit 1" 600 "$NODE0_ID")
  wait_for_command "$command_id" "$NODE0_ID"
}

db_reset() {
  log "Resetting the database"
  local command_id
  command_id=$(send_command "$MYSQL -e 'DROP DATABASE IF EXISTS jobrunr_perf; CREATE DATABASE jobrunr_perf;'" 300 "$NODE0_ID")
  wait_for_command "$command_id" "$NODE0_ID"
}

db_fetch_log() { :; }

db_configuration_details() {
  [ "$DB_TYPE" != ec2 ] || echo "- mysql_extra_args: \`${MYSQL_EXTRA_ARGS:-none}\`"
}

db_log_details() { :; }
