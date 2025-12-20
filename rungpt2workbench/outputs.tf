output "instance_id" {
  value = aws_instance.this.id
}

output "public_ip" {
  value = aws_instance.this.public_ip
}

output "ami_id" {
  value = data.aws_ami.workbench_latest.id
}

output "ami_name" {
  value = data.aws_ami.workbench_latest.name
}
