// Copyright 2023 The Forgotten Server Authors. All rights reserved.
// Use of this source code is governed by the GPL-2.0 License that can be found in the LICENSE file.

#ifndef FS_PROXYHEADER_H
#define FS_PROXYHEADER_H

#include <cstdint>
#include <optional>
#include <string>
#include <string_view>

namespace tfs::net {

// Longest line the PROXY protocol v1 allows, line end included.
inline constexpr size_t PROXY_HEADER_MAX_LENGTH = 107;

/**
 * Reads "PROXY TCP4 <player> <server> <port> <port>" (without the line end) and
 * returns the player's address the way Connection::getIP() does.
 *
 * The server keeps addresses in 32 bits. A TCP6 player gets a fixed address in
 * 240.0.0.0/4, which nobody can have on the internet, made from the first 64
 * bits (one household), so bans and connection limits still work.
 */
inline std::optional<uint32_t> parseProxyHeader(std::string_view line)
{
	const auto nextWord = [&line]() {
		const size_t end = line.find(' ');
		const std::string_view word = line.substr(0, end);
		line.remove_prefix(end == std::string_view::npos ? line.size() : end + 1);
		return word;
	};

	if (nextWord() != "PROXY") {
		return std::nullopt;
	}

	const std::string_view family = nextWord();
	const std::string player{nextWord()};

	asio::error_code error;
	if (family == "TCP4") {
		const auto address = asio::ip::make_address_v4(player, error);
		if (error || address.is_unspecified()) {
			return std::nullopt;
		}
		return htonl(address.to_uint());
	}

	if (family == "TCP6") {
		const auto address = asio::ip::make_address_v6(player, error);
		if (error || address.is_unspecified()) {
			return std::nullopt;
		}

		uint32_t hash = 2166136261u; // FNV-1a
		const auto bytes = address.to_bytes();
		for (size_t i = 0; i < 8; ++i) {
			hash = (hash ^ bytes[i]) * 16777619u;
		}
		return htonl(0xF0000000u | (hash & 0x0FFFFFFFu));
	}
	return std::nullopt;
}

} // namespace tfs::net

#endif // FS_PROXYHEADER_H
