import { ajax } from "discourse/lib/ajax";

// Caches the expert lookup per tag so the badge on every post and the topic rail
// share one request per tag, not one per post. Entries expire after a short TTL
// so a newly granted or revoked SME appears without a full reload, while a busy
// topic still collapses its many badges into one request per tag.
const TTL_MS = 30_000;
const cache = new Map();

export async function expertsForTag(tagName) {
  const entry = cache.get(tagName);
  if (entry && Date.now() - entry.at < TTL_MS) {
    return entry.promise;
  }

  const promise = ajax(`/sage-rep/experts/tag/${encodeURIComponent(tagName)}`)
    .then((data) => {
      const byUsername = new Map();
      data.experts.forEach((e) => byUsername.set(e.username, e));
      return byUsername;
    })
    .catch(() => new Map());

  cache.set(tagName, { promise, at: Date.now() });
  return promise;
}

export function resetExpertsCache() {
  cache.clear();
}
