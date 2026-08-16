# tf-greetings

A tiny Terraform project to learn how **modules** work. No cloud account needed —
everything runs locally.

## What this project does

It says "Hello" to two different names, using the **same reusable code** twice.
Terraform writes the greetings out as `.txt` files on your disk.

## The folder structure

```
tf-greetings/
├── main.tf                     ← the "root module" (where you run terraform apply)
└── modules/
    └── greeter/                ← a reusable "child module"
        ├── main.tf              ← what it actually creates (a file)
        ├── variables.tf         ← its input(s)
        ├── outputs.tf           ← its output(s)
        └── versions.tf          ← which provider it needs
```

## Step 1 — the reusable module (`modules/greeter/`)

Think of this folder as a **class** — a reusable definition — and each
`module` block in Step 2 as an **instance** of it. Two instances can have
different inputs (a constructor argument), and each keeps its own state:
Terraform tracks them separately, updates one without touching the other,
and you can destroy one without affecting the other. (That's slightly
different from calling a plain function, which just computes a value and
forgets everything — a module instance sticks around and is managed over
time.)

**`variables.tf`** — the constructor's parameter:
```hcl
variable "name" {
  type    = string
  default = "Jane Doe"
}
```
If nobody says who to greet, it defaults to `"Jane Doe"`.

**`main.tf`** — the method body: what it actually *does*:
```hcl
resource "local_file" "greeting" {
  filename = "${path.module}/greeting-${var.name}.txt"
  content  = "Hello, ${var.name}!"
}
```
It creates a real file on disk, named after the input, containing the greeting.

**`outputs.tf`** — a getter, exposing part of the instance's state:
```hcl
output "greeting" {
  value = "Hello, ${var.name}!"
}
```
So other parts of the project can read the greeting text without opening the file.

**`versions.tf`** — declares that this module needs the `local` provider
(the plugin that knows how to create files on your machine):
```hcl
terraform {
  required_providers {
    local = {
      source  = "hashicorp/local"
      version = "~> 2.0"
    }
  }
}
```
`source = "hashicorp/local"` tells Terraform *where to download the plugin
from*: the Terraform Registry, at
[registry.terraform.io/providers/hashicorp/local](https://registry.terraform.io/providers/hashicorp/local/latest/docs).

A provider is a plugin that adds one or more **resource types** you can use.
The `local` provider adds `local_file` (and a couple others). The resource
block in `main.tf`:
```hcl
resource "local_file" "greeting" { ... }
```
is documented on that same registry site, one level deeper, at
[.../local/latest/docs/resources/file](https://registry.terraform.io/providers/hashicorp/local/latest/docs/resources/file)
— that page lists every argument `local_file` accepts (`filename`, `content`,
plus optional ones like `file_permission`) and everything it outputs back
(`id`, `content_md5`, etc). Every provider's registry page works the same
way: one page for the provider itself, one sub-page per resource/data source
it provides.

## Step 2 — calling the module (root `main.tf`)

The root `main.tf` is where we **call** the `greeter` module — twice, with
different inputs:

```hcl
module "greet_default" {
  source = "./modules/greeter"
  name   = "Alice"
}

module "greet_alice" {
  source = "./modules/greeter"
  # no "name" given → uses the default, "Jane Doe"
}
```

Each `module` block is a separate **instance**: same code, different input,
tracked separately by Terraform.

> **Careful, the names are a little backwards:** `greet_default` is the one
> that *overrides* the name to `"Alice"`, and `greet_alice` is the one that
> actually falls back to the *default* (`"Jane Doe"`). The block label
> (`greet_default`, `greet_alice`) is just an arbitrary identifier — it
> doesn't have to describe what the instance does, and here it doesn't.

Then we collect both greetings into one output:
```hcl
output "results" {
  value = [module.greet_alice.greeting, module.greet_default.greeting]
}
```

## Step 3 — running it (the Terraform command lifecycle)

Run these from the root folder (`tf-greetings/`, where the root `main.tf`
lives), in this order:

### `terraform init`
```bash
terraform init
```
The **first command you run** in any Terraform project (and again any time
you add/change a provider or module `source`). It:
- downloads the provider plugins listed in `required_providers` (here,
  `hashicorp/local`)
- sets up the `modules/` reference so `module` blocks can find their code
- writes `.terraform.lock.hcl`, which pins the *exact* provider version
  installed, so everyone on the project gets the same one

### `terraform plan`
```bash
terraform plan
```
A **dry run** — shows what Terraform *would* do, without doing it. Reads
your `.tf` files, compares them against `terraform.tfstate` (what it
already created), and prints a diff: `+` create, `~` change in place, `-`
destroy. Safe to run as often as you like — it never touches real
resources.

### `terraform apply`
```bash
terraform apply
```
Runs the same comparison as `plan`, shows you the diff, asks
`Do you want to perform these actions?`, and — if you type `yes` — actually
creates/changes/destroys resources for real. (Add `-auto-approve` to skip
the confirmation prompt, e.g. in CI — but skip that flag while learning, so
you get in the habit of reading the diff first.)

### `terraform destroy`
```bash
terraform destroy
```
The reverse of `apply` — deletes every resource Terraform is currently
tracking in `terraform.tfstate` (here, both `greeting-*.txt` files). Also
asks for a `yes` confirmation first. Use this to clean up everything this
project created.

### `terraform show`
```bash
terraform show
```
Prints what's currently in `terraform.tfstate` in human-readable form — a
quick way to see what Terraform believes exists right now, without
re-running a plan.

### `terraform state list`
```bash
terraform state list
```
Lists every resource Terraform is tracking, by its address (e.g.
`module.greet_alice.local_file.greeting`). Handy for confirming an
instance exists before you reference it elsewhere.

### `terraform validate`
```bash
terraform validate
```
Checks your `.tf` files are syntactically valid and internally consistent
(e.g. no reference to an undeclared variable) — doesn't touch state or
providers at all. Fast sanity check while editing.

**Typical loop while learning:** `init` once, then edit `.tf` files →
`validate` → `plan` → `apply` → repeat. `destroy` when you're done and want
a clean slate.

## What gets created

Two files appear inside `modules/greeter/`:

| File | Content |
|---|---|
| `greeting-Alice.txt` | `Hello, Alice!` |
| `greeting-Jane Doe.txt` | `Hello, Jane Doe!` |

And the root output prints:
```
results = [
  "Hello, Jane Doe!",
  "Hello, Alice!",
]
```

## Key ideas to remember

- **A module is just a folder of `.tf` files.** Even your root folder is a
  module — Terraform calls it "the root module."
- **`module "X" { source = ... }`** is how one module *instantiates* another
  — closer to instantiating a class than calling a function, since each
  instance persists and is individually managed over time (see Step 1). The
  values you pass in (like `name = "Alice"`) are its constructor arguments.
- The label after `module` (`"greet_default"`, `"greet_alice"`) is just an
  arbitrary instance name — Terraform doesn't infer any behavior from it.
- **`variables.tf`** = inputs. **`outputs.tf`** = what it gives back.
  **`main.tf`** = the actual work (creating resources) — it's just a naming
  convention, not a special file.
- **`path.module`** = the folder the current code lives in. **`path.root`** =
  the folder you ran `terraform apply` from. They're different when a module
  is called from somewhere else, like here.
- Terraform remembers what it created in `terraform.tfstate`. Run `terraform
  plan` again anytime — if nothing changed, it'll say "No changes."
