module "greet_default" {
  source = "./modules/greeter"
  name   = "Alice"
}

module "greet_alice" {
  source = "./modules/greeter"
}

output "results" {
  value = [module.greet_alice.greeting, module.greet_default.greeting]
}
