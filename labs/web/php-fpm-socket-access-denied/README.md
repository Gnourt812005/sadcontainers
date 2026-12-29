# php-fpm-socket-access-denied: inventory page unavailable

**Level:** Medium · **Time:** 25m · **Tags:** languages, web-servers, apache, php

The inventory page at `http://127.0.0.1:8431/` stopped working after access restrictions were tightened. Apache and PHP-FPM are running.

**Task:** restore the inventory page and its seeded records. The unrelated private directory at `/srv/private` must remain inaccessible to PHP. The page must still work after both services restart.

Check: `make lab-check NAME=php-fpm-socket-access-denied` (from the repo root, on your host).
