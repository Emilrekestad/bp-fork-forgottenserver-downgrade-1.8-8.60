#include "../otpch.h"

#include "../proxyheader.h"
#include "../tools.h"

#include "test_support.h"

using tfs::net::parseProxyHeader;

TEST_CASE(test_proxy_header_ipv4)
{
	const auto ip = parseProxyHeader("PROXY TCP4 203.0.113.7 127.0.0.1 1 7172");
	CHECK(ip.has_value());
	CHECK(convertIPToString(*ip) == "203.0.113.7");
}

TEST_CASE(test_proxy_header_ipv6_is_one_address_per_household)
{
	const auto first = parseProxyHeader("PROXY TCP6 2001:db8:1:2::10 ::1 1 7172");
	const auto sameHome = parseProxyHeader("PROXY TCP6 2001:db8:1:2:aaaa::1 ::1 1 7172");
	const auto otherHome = parseProxyHeader("PROXY TCP6 2001:db8:1:3::10 ::1 1 7172");
	CHECK(first.has_value() && sameHome.has_value() && otherHome.has_value());
	CHECK(*first == *sameHome);
	CHECK(*first != *otherHome);
	CHECK((ntohl(*first) >> 28) == 0xF);
}

TEST_CASE(test_proxy_header_refuses_bad_lines)
{
	CHECK(!parseProxyHeader(""));
	CHECK(!parseProxyHeader("PROXY UNKNOWN"));
	CHECK(!parseProxyHeader("PROXY TCP4"));
	CHECK(!parseProxyHeader("PROXY TCP4 0.0.0.0 127.0.0.1 1 7172"));
	CHECK(!parseProxyHeader("PROXY TCP4 2001:db8::1 ::1 1 7172"));
	CHECK(!parseProxyHeader("GET / HTTP/1.1"));
}

TFS_TEST_MAIN()
