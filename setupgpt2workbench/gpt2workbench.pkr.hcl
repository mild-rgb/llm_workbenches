packer {
  required_plugins {
    amazon = {
      version = ">= 1.2.8"
      source  = "github.com/hashicorp/amazon"
    }
  }
}

source "amazon-ebs" "ubuntu" {
  ami_name      = "packer-t3-workbench"
  instance_type = "t3.xlarge"
  region        = "eu-north-1"
  source_ami    = "ami-073130f74f5ffb161"
  ssh_username  = "ubuntu"
  launch_block_device_mappings {
    device_name           = "/dev/sda1" # root device
    volume_size           = 38          # size in GB
    volume_type           = "gp3"       # SSD
    delete_on_termination = true
  }
}

build {
  name = "make-workbench"
  sources = [
    "source.amazon-ebs.ubuntu"
  ]



  provisioner "file" {
    source      = "requirements.txt"
    destination = "/tmp/requirements.txt"
  }

  provisioner "shell" {
    inline = [
      "sudo apt-get update",
      "sudo apt-get install -y python3-venv",
      "sudo python3 -m venv /opt/vvv",
      "sudo /opt/vvv/bin/pip install --upgrade pip",
      "sudo /opt/vvv/bin/pip install -r /tmp/requirements.txt"
    ]

  }

}
