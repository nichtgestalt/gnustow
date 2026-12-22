# Configure xremap

## Witouth sudo

sudo gpasswd -a YOUR_USER input
mkdir /etc/udev/rules.d/
echo 'KERNEL=="uinput", GROUP="input", TAG+="uaccess"' | sudo tee /etc/udev/rules.d/input.rules


## Proper way (secure) ##
## =================== ##

### create a system user named xremap

sudo useradd --no-create-home --shell /bin/false --user-group --groups input --system xremap

# Note: The xremap user should only be used for this one purpose,
# to preserve security separation. Do not add your own user to the
# xremap group either for the same reason.

### place your config file a central location

sudo mkdir -p /etc/xremap

### copy your config file to /etc/xremap/config.yml
### change ownership of the file:

sudo chown xremap:xremap /etc/xremap/config.yml
sudo chmod 644 /etc/xremap/config.yml

### Create groups for socket feature (optional)

# Add a group for each user that will use xremap.
sudo groupadd --system xremap-username1
sudo groupadd --system xremap-$USER

# Add each user to its respective group
sudo usermod --append --groups xremap-username1 username1
sudo usermod --append --groups xremap-$USER $USER

# Note: You will have to restart for the new groups to take effect.

# Note: xremap will be enabled for all users, even those that 
# do not have a xremap-username group, but application-specific 
# remapping will only work for users with a corresponding 
# xremap-username group.


[Unit]
Description=Xremap
After=default.target

[Service]
ExecStart=/usr/bin/xremap --desktop=socket --watch=device /etc/xremap/config.yml
Restart=always
StandardOutput=journal
StandardError=journal
User=xremap
Group=xremap
SupplementaryGroups=input
RuntimeDirectory=xremap
RuntimeDirectoryMode=0755
RuntimeDirectoryPreserve=yes
Environment=RUST_LOG=warn # The default logging level

# Uncomment the following lines for the socket variant.
# Remember to enter the right username and their corresponding uid.
# To get the uid of the current user run "id" in the terminal, and `sudo -u username id` for other users.
#ExecStartPre=install --directory --mode 2770 --owner xremap --group xremap-username1 /run/xremap/uid
#SupplementaryGroups=xremap-username1
#ExecStartPre=install --directory --mode 2770 --owner xremap --group xremap-username2 /run/xremap/uid
#SupplementaryGroups=xremap-username2

[Install]
WantedBy=default.target

# Adapt the arguments to xremap in ExecStart. At least consider 
# if you want --desktop=none or --desktop=socket

# also: keep in mind that other init systems might need other ways
# to configure a service like xremap.

# when you configure the autostart file or user service of xremap
# put this into it:

xremap --bridge
























