resource "local_file" "greeting" {
  filename = "${path.module}/greeting-${var.name}.txt"
  content  = "Hello, ${var.name}!"
}
