# Security reporting

Do not open a public issue containing device keys, the central deployment key, AMI credentials, caller data, or PBX logs with personal information.

Create and rotate device keys in the Issabel panel. Never commit operational credentials or real server configuration to this repository. The Issabel installer generates its AMI secret at install time.
