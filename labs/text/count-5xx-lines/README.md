# count-5xx-lines: how many server errors?

**Level:** Easy · **Time:** 15m · **Tags:** linux-bash, bash, data-processing

The shop's web server writes its access log to `/var/log/shop/access.log`.
The ops team wants one number: how many requests got a server error (a 5xx status code) in that log.

**Task:** count the requests whose HTTP status is 500 to 599, and write only that number, in digits, to `/home/learner/answer.txt`. Leave the log file as it is.

Check: `make lab-check NAME=count-5xx-lines` (from the repo root, on your host).
