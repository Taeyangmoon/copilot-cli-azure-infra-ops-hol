// Example parameters for main.bicep.
// 1) Generate an SSH key for the lab:   ssh-keygen -t rsa -b 4096 -f ~/.ssh/copilotlab -N ''
// 2) Paste the PUBLIC key below:        cat ~/.ssh/copilotlab.pub
// 3) Deploy:  az deployment group create -g <your-lab-rg> -f main.bicep -p main.sample.bicepparam
using './main.bicep'

param namePrefix = 'cplab'
param adminUsername = 'azureuser'
param adminPublicKey = 'ssh-rsa AAAAB3NzaC1yc2E...REPLACE_WITH_YOUR_PUBLIC_KEY... copilotlab'
