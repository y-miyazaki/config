# static-sites

Terraform for the marketing static sites.

| Environment | Directory       |
| ----------- | --------------- |
| staging     | `envs/staging/` |
| prod        | `envs/prod/`    |

Run `terraform init && terraform plan` inside an environment directory.
Where state lives and how to inspect it: [state handling](docs/state.md).
See `examples/minimal/` for a stand-alone use of the site module.
