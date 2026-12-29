# filebeat-path-logstash-filter-drift: missing completion records

**Level:** Medium · **Time:** 30m · **Tags:** elk, observability, podman

The document-processing API accepts jobs and writes completion records, but searches in the logging backend return none. All four containers appear to be running.

**Task:** restore delivery of new completion records to the `folio-completions` Elasticsearch index. Keep the application's image, code, and structured logging format unchanged. Keep Filebeat and Logstash in the delivery path.

This is a stack lab: your shell is on the host, in the stack's work directory. The job endpoint is `POST http://127.0.0.1:8873/jobs` with a JSON body such as `{"job_id":"review-123"}`. Elasticsearch is at `http://127.0.0.1:8874`. A new job's completion document must be searchable within 45 seconds. Initial Elasticsearch startup can take a couple of minutes.

Check: `make lab-check NAME=filebeat-path-logstash-filter-drift` (from the repo root, on your host).
