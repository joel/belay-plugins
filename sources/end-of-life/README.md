# End of life

Warns about the last day of a version line, as [endoflife.date](https://endoflife.date) knows it: "PostgreSQL 14 gets no more updates after 2026-11-12". Belay tells you when the line that you run has less than 90 days left, or none.

## What it does not do

- It knows nothing about security holes.
- It says nothing about a line that has no last day yet, or that is over without a known day.
- It does not know every image. An unknown one gets no warning and no error.
- It counts the normal end, not paid or extended support, such as Ubuntu's Expanded Security Maintenance.
- It does not look into an image. It does not know which Debian or which PostgreSQL is inside another program.

## Token

None.

## Settings

Nothing to write for a service whose image says what it is. It knows the official images of Docker Hub that are called like their product (`postgres`, `traefik`, `redis`, `nginx`, `nextcloud`, `mongo`, ...), images such as `grafana/grafana` or `quay.io/keycloak/keycloak`, and those that endoflife.date lists itself.

For the others, write the product: the last word of the address of its page at endoflife.date.

```yaml
services:
  database:
    warnings: { end-of-life: { product: postgresql } }
  # No warnings for this one.
  notes:
    warnings: { end-of-life: off }
```

| Setting | Where | Meaning | Default |
| --- | --- | --- | --- |
| `image` | service | The image without tag and digest | the image of the service |
| `product` | service | The name at endoflife.date. It counts more than the image | read from the image |

## Good to know

- Belay compares the ranges with the version of the service, which comes from the tag of its image. Write a `product` only when both count the same way: the PostgreSQL 17 inside an image with its own numbers cannot be seen.
- A line `17` means `>= 17, < 18`, a line `3.5` means `>= 3.5, < 3.6`. Where a product has `9.6` beside `9`, the line `9` leaves 9.6 out: `>= 9, < 9.6` and `>= 9.7, < 10`.
- Lines with names that are no numbers, such as `11-26h2`, are left out. The newest 300 count.
- One request for most images. Others need the list of all identifiers too (about 170 KB, once a day for each such service).

## Try it

```sh
belay plugin test end-of-life
belay plugin run end-of-life warnings --set image=docker.io/library/postgres
```
