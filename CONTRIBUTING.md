# Contributing to Trefle

Thanks for helping. Trefle has one maintainer, so small, focused contributions
land fastest.

## Reporting

- **Wrong or missing data on a plant**: the fastest path is a correction through
  the API or the website, see
  [Reporting errors](https://docs.trefle.io/docs/guides/reporting-errors). Open an
  issue only when the problem affects many species.
- **Bug or idea**: open an [issue](https://github.com/treflehq/trefle-api/issues/new/choose).
  Include the request you sent and the response you got.
- **Security problem**: do not open a public issue. Write to the maintainer
  through the contact section of [trefle.io/about](https://trefle.io/about#contact).

## Changing the code

1. Open or pick an issue first, so the change is agreed before it is written.
2. One branch and one pull request per issue, against `master`.
3. Keep the three CI jobs green: `bundle exec rspec`, `bundle exec rubocop`
   (no new offence; existing debt is frozen in `.rubocop_todo.yml`) and
   `bundle exec brakeman -q`.
4. If you change a request spec that rswag documents, regenerate the OpenAPI
   spec with `bundle exec rake rswag:specs:swaggerize` and commit it. CI fails
   when it is out of date.
5. A change visible to API clients also updates the documentation in
   [treflehq/documentation](https://github.com/treflehq/documentation).
6. Do not break a public `/api/v1` route or field without discussing it in an
   issue first.

## Commit messages

Short, in English, imperative mood, with the issue number:
`Answer 400, not 500, to a nested page parameter (#488)`.

## Data changes

Bulk data changes (imports, merges, mass corrections) go through a replayable
migrator in `lib/migrators/` and `app/workers/migrators/`, run as a dry run
first. Values written by a person carry the `community` source; data imported
from a reference dataset never does. See [TAXONOMY.md](TAXONOMY.md) for which
source wins on names.
