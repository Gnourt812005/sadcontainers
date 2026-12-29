# word-ranking-message-normalization: rank transcript words

**Level:** Medium · **Time:** 25m · **Tags:** linux-bash, bash, data-processing

An operations transcript at `/srv/operations/transcript.txt` needs a reproducible report of its six most frequent message words. Each line has a timestamp, speaker, and message separated by `|` characters.

**Task:** write `/home/learner/message-ranking.tsv` with exactly six lines, each containing a lowercase word, a tab, and its count. Count only message fields. Words consist of ASCII letters with apostrophes allowed only between letters; normalize curly apostrophes (`’`) to straight apostrophes (`'`), and treat hyphens and other punctuation as separators. Order by descending count, breaking ties by ASCII word order. Leave the transcript unchanged.

Check: `make lab-check NAME=word-ranking-message-normalization` (from the repo root, on your host).
