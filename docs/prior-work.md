# What earlier work says about replayed memories

A replayed memory puts earlier turns back into a model's history as its own.
Mechanically that is a prefill: text in the assistant's place that this run of
the model didn't write. So work on whether models notice prefills applies
directly. Four papers, read for what they show and where they stop.

## Prefill Awareness in Large Language Models

Wang, Mahajan, Africa and others, June 2026. https://arxiv.org/abs/2606.12747

- **Some models can tell, when asked.** Claude Opus 4.5 flagged planted text
  that went against its preferences in 9 to 35% of cases, and never flagged
  its own. With stronger prompting it caught 95% of planted reasoning.
- **They rarely say so unasked.** Told only to continue, models almost never
  mention a replaced turn. Opus 4.5 and 4.6 sometimes do.
- **Noticing and resisting are separate.** A planted earlier turn, the case
  closest to a replay, was flagged about 9% of the time but argued against
  about 33% of the time.
- **They follow different cues.** Style mostly decides whether text is flagged
  as foreign. Agreement with the model's preferences mostly decides whether it
  is acted on.
- **Formatting gives it away.** Hidden tags left in by one tool changed how
  often turns were disowned.
- **Saying "not me" isn't always right.** Opus 4.6 disowned nearly all coding
  transcripts, most of its own successful ones included.

## From Simulation to Enaction

Asvin G. and Lindsey, May 2026. https://arxiv.org/abs/2605.25459

- **Models read their own words differently.** Five open models were each
  surer of what came next after their own text than after another model's,
  even with the same prompts. The effect grew with size and was absent in the
  base models.
- **It is mostly implicit.** Explicitly reporting a prefill used a different
  mechanism from this quiet recognition.
- **Limits:** open models up to about 70B, compared across families. It
  doesn't test two versions from the same maker.

## Emergent Introspective Awareness in Large Language Models

Lindsey, January 2026. https://arxiv.org/abs/2601.01828

- **"I meant to say that" can be induced.** Models usually disowned a random
  word put in their mouths. When the matching concept was planted in their
  internal state beforehand, they claimed it, and made up a reason.
- **Order matters.** Planting it after the word had no such effect.

## E-mem

Wang, Lin and others, ICML 2026. https://arxiv.org/abs/2601.21714

- **Keeps memories whole.** Small helper models each hold an uncompressed
  stretch of the past. The relevant ones are woken for a question, reason over
  their stretch, and pass dated findings to a main model.
- **It works for recall:** F1 of 54% on LoCoMo, 7.75 points above the next
  best on average, at over 70% lower token cost.
- **It isn't about ownership.** The paper calls this re-experiencing, but the
  main model receives a report. In this repo's experiments, reports are the
  form that never produced "I remember".

## What this means here

- **An instance saying "I remember" is weak evidence.** Such claims can be
  induced, and noticing often goes unsaid. Behaviour is a better measure.
- **"What matters is the slot, not the words" is too strong.** Being in the
  model's own turns matters, but style, formatting and fit with its
  preferences do too.
- **Marks added to a model's own turns are a possible giveaway.** Replays here
  put a date in front of every message, the model's own included. Dating only
  what it received would leave its words as it wrote them. Untested.
- **Which model wakes may matter.** Text written by one model and replayed to
  another isn't the second one's own in the sense these papers measure. None
  of the four tests successive versions of one model.
- **A replay and a forgery look the same from inside.** Pointers, hashes and a
  manifest are what let anyone, the model included, tell them apart.
