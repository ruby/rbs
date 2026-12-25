# Regression test for Resolv::DNS#getresource / #getresources /
# #each_resource / #extract_resources overload narrowing.
#
# Each per-subclass overload must come before the trailing
# `singleton(Resolv::DNS::Query)` fallback; the method calls below rely on
# the narrowed return/block-parameter type and will fail Steep if the
# overload order breaks or a leaf overload is dropped.

dns = Resolv::DNS.new

dns.getresource("example.com", Resolv::DNS::Resource::IN::A).address
dns.getresources("example.com", Resolv::DNS::Resource::IN::A).each { |r| r.address }

dns.getresource("example.com", Resolv::DNS::Resource::IN::AAAA).address

mx = dns.getresource("example.com", Resolv::DNS::Resource::IN::MX)
mx.exchange
mx.preference

srv = dns.getresource("example.com", Resolv::DNS::Resource::IN::SRV)
srv.port
srv.priority
srv.target
srv.weight

dns.getresource("example.com", Resolv::DNS::Resource::IN::TXT).strings

soa = dns.getresource("example.com", Resolv::DNS::Resource::IN::SOA)
soa.mname
soa.expire

dns.getresource("example.com", Resolv::DNS::Resource::IN::CNAME).name
dns.getresource("example.com", Resolv::DNS::Resource::IN::PTR).name
dns.getresource("example.com", Resolv::DNS::Resource::IN::NS).name

dns.getresource("example.com", Resolv::DNS::Resource::Generic).data

sb = dns.getresource("example.com", Resolv::DNS::Resource::IN::ServiceBinding)
sb.priority
sb.target
sb.service_mode?

# Block parameter is narrowed too.
dns.each_resource("example.com", Resolv::DNS::Resource::IN::MX) do |r|
  r.exchange
end

msg = Resolv::DNS::Message.new(0)
dns.extract_resources(msg, "example.com", Resolv::DNS::Resource::IN::A) do |r|
  r.address
end

# Fallback overload: Resolv::DNS::Resource::ANY is a Query subclass but has no
# dedicated overload, so the trailing `singleton(Resolv::DNS::Query)` picks it
# up and the result is typed as the base `Resolv::DNS::Resource`.
dns.getresources("example.com", Resolv::DNS::Resource::ANY)
