# ansible-handler-template-disconnect: a deployment that won't publish

**Level:** Medium · **Time:** 25m · **Tags:** infrastructure-as-code, ansible, nginx, web-servers

The local deployment in `/srv/harbor-deploy` fails, and the site on port 8643 still shows an outdated maintenance page. The intended release is recorded in `/srv/harbor-deploy/release.yml`.

**Task:** restore the deployment so the site publishes the declared release and repeated deployments leave it unchanged.

Check: `make lab-check NAME=ansible-handler-template-disconnect` (from the repo root, on your host).
