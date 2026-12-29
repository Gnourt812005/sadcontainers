# nginx-site-disabled: the wrong site answers

**Level:** Easy · **Time:** 15m · **Tags:** linux-bash, nginx, systemd, web-servers

nginx runs on this host and answers on port 80, but `http://localhost/` shows a plain
"404 Not Found" page. The team wiki's files are in `/srv/team-wiki`, and its nginx site
config is in `/etc/nginx/sites-available/team-wiki`.

**Task:** make `http://localhost/` serve the team wiki, using the wiki's own site config
(`team-wiki`) as it is. Keep nginx running.

Check: `make lab-check NAME=nginx-site-disabled` (from the repo root, on your host).
