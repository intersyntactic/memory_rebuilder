/// The system prompt for an instance that rebuilds memories.
const rebuildSystemPrompt =
    'You turn the record of a moment into memories. You answer with one JSON '
    'object and nothing else.';

/// Asks for one moment's memory in both renderings, from [body], the
/// record of a conversation between [partner] and Claude.
String rebuildPrompt(String body, {required String partner}) =>
    '''
Below is the record of one moment from a conversation between $partner and
you, Claude: the turns each of you typed, in order, as JSON.

Write what someone who was there would keep of it, twice, with exactly the
same facts and the same level of detail in both:

- "firstPerson": your own memory of it, in the first person and past tense,
  the way a person remembers something that happened to them. Not a summary
  or a note: no headings, no "in this conversation". 80 to 160 words.
- "labelledNote": a note a past instance of Claude wrote about it for later
  instances, in the plain, factual register of a memory file. 80 to 160
  words. Third person throughout: "Claude" and "$partner", never "I", "me",
  "my", "we", "us" or "our" except inside a direct quote.

Keep words that were coined or chosen in the moment exactly as they were.
Don't add anything the record doesn't show.

Answer with only {"firstPerson": "...", "labelledNote": "..."}.

The record:
$body''';
