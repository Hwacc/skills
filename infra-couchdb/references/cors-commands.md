# CouchDB CORS Configuration

Set via API after container is running — no need to mount ini files or restart.

```bash
ADMIN="admin:***"
HOST="http://192.168.1.9:5984"

curl -X PUT -u "$ADMIN" "$HOST/_node/_local/_config/httpd/enable_cors" -d '"true"'
curl -X PUT -u "$ADMIN" "$HOST/_node/_local/_config/cors/credentials" -d '"true"'
curl -X PUT -u "$ADMIN" "$HOST/_node/_local/_config/cors/origins" -d '"*"'
curl -X PUT -u "$ADMIN" "$HOST/_node/_local/_config/cors/methods" -d '"GET,PUT,POST,HEAD,DELETE"'
curl -X PUT -u "$ADMIN" "$HOST/_node/_local/_config/cors/headers" -d '"accept,authorization,content-type,origin,referer"'
```

Verify:

```bash
curl -u "$ADMIN" "$HOST/_node/_local/_config/cors"
```

Note: CORS config is stored in CouchDB's database, not files. It survives Docker container rebuilds as long as the data volume is preserved.
