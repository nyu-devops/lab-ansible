terraform {
  required_version = ">= 1.0"

  required_providers {
    multipass = {
      source  = "todoroff/multipass"
      
    }
  }
}

provider "multipass" {}
