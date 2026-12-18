# Trefle

[![CI](https://github.com/treflehq/trefle-api/actions/workflows/ci.yml/badge.svg)](https://github.com/treflehq/trefle-api/actions/workflows/ci.yml) [![Latest tag](https://img.shields.io/github/v/tag/treflehq/trefle-api?sort=semver)](https://github.com/treflehq/trefle-api/tags) [![License: AGPL v3](https://img.shields.io/github/license/treflehq/trefle-api)](LICENSE.md)

Trefle is a free botanical REST API: search and query plant species, their
taxonomy, distributions, traits and images. This repository holds the API, the
public website ([trefle.io](https://trefle.io)) and the admin back-office.

- Documentation: [docs.trefle.io](https://docs.trefle.io) (guides) and
  [docs.trefle.io/reference](https://docs.trefle.io/reference) (OpenAPI reference)
- Roadmap: [ROADMAP.md](ROADMAP.md)
- Bugs and ideas: [issues](https://github.com/treflehq/trefle-api/issues)
- Contributing: [CONTRIBUTING.md](CONTRIBUTING.md)

## Stack

Rails 8.1 on Ruby 3.4, PostgreSQL, Redis and Sidekiq, Memcached, OpenSearch
(Searchkick), React for the admin bundle. The OpenAPI spec is generated from the
request specs (rswag) and served at `/api/v1/openapi.yaml`.

Data acquisition (crawlers and dataset readers) lives in a separate private
repository. This one boots and passes its test suite without it.

## Running it locally

```bash
cp .env.local.example .env.local   # then fill in PG_USERNAME, DEVISE_JWT_SECRET_KEY, REDIS_URL...
bundle install && yarn install
bin/rails db:prepare
bin/dev                            # Rails server + admin JS bundle in watch mode
```

Tests and lint, the same gates as CI:

```bash
bundle exec rspec
bundle exec rubocop
bundle exec brakeman -q
```

The suite needs PostgreSQL, Redis and OpenSearch running. Releases and
deployment are described in [DEPLOYMENT.md](DEPLOYMENT.md).

## Reference documents

- [TAXONOMY.md](TAXONOMY.md): which source decides plant names, and how names are written.
- [CORRECTION_SPECS.md](CORRECTION_SPECS.md): the fields a community correction can change.
- [DEPLOYMENT.md](DEPLOYMENT.md): release, canary, switch and rollback.

## Licences and citation

The code is licensed under the [AGPL-3.0](LICENSE.md). The compiled database is
published under CC BY 4.0: see [trefle.io/terms](https://trefle.io/terms) and
[CITATION.cff](CITATION.cff) for how to credit it.

## Supporting Trefle

Trefle runs on donated time and paid servers. If it is useful to you, you can
[sponsor it on GitHub](https://github.com/sponsors/treflehq) or see
[trefle.io/donate](https://trefle.io/donate).
