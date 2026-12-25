class_name UpdateKey
## Public key that signs the published archives (tools/update_key_setup.sh makes it; the private
## key lives only in the code repo's secret UPDATE_SIGNING_KEY). "": no update can be installed.
const PEM := """
-----BEGIN PUBLIC KEY-----
MIIBojANBgkqhkiG9w0BAQEFAAOCAY8AMIIBigKCAYEApvv9/cQhe8yxiXOYjVaK
P7cPsIUR5/dmVPt3/8c+qPczUM58c7tCXw97J0Vkzq7v0u68OvOHMvVWizFHXIlF
mPzgQdGnl2Hro7tv1JfLQfT7UtNITofuoLjzhjZP00PNVhMcCHQstkCVjFA52hCU
5kHM5Zm4+C9s5xAg1nY34/51VWWFQyU1sLVJAwHGwsk5BHAnM9+e+07N7PR95GBq
TPLM043QgNMddnzc7KymgdZClkTGTWgaHkBGGX7uqGAHZRfVSvrx5NmA1h4eRZGO
Hayp32KrRnKX+FZ5B8UbwRDnNNfsGGw9KopcZOVn3v40ZjGN1gL7sLj8SXpLuigu
DNl8hL9R3+4WwL/VdBnPRFtdsQs7M99WDX4KaUZqZpfUSSQabrF1uq1qezTgF4yM
RNpr5iyCIlxvl+7Af8/W0VSISgdwrdlIMnmPaFq1upQmebjd4YImOZ64ehWe4Iy/
aGG5q+/H5FvCPTlK7Gx0kPdcCFKS3vibO40tyTP5md8rAgMBAAE=
-----END PUBLIC KEY-----
"""
