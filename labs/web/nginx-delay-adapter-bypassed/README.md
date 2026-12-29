# nginx-delay-adapter-bypassed: previews arrive too quickly

**Level:** Medium · **Time:** 25m · **Tags:** web-servers, nginx, systemd

The document preview demonstration should include a noticeable pause, but requests to `http://127.0.0.1:8538/preview` return immediately. The renderer is also available directly on port 8539 for comparison.

**Task:** restore the demonstration so preview requests through port 8538 return the renderer's response in 1.3–2.3 seconds. Direct renderer requests on port 8539 must take less than 400 ms. Both behaviors must survive service restarts; leave the renderer code unchanged.

Check: `make lab-check NAME=nginx-delay-adapter-bypassed` (from the repo root, on your host).
