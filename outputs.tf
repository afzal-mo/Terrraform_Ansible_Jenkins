output "jenkins_public_ip" {
  value = aws_instance.jenkins.public_ip
}

output "ansible_private_ip" {
  value = aws_instance.ansible_controller.private_ip
}

output "managed_node_private_ip" {
  value = aws_instance.managed_node.private_ip
}