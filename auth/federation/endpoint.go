package federation

import (
	"errors"
	"net/netip"
	"net/url"
	"regexp"
	"strconv"
	"strings"
)

var dottedDecimalIPv4 = regexp.MustCompile(`^(?:0|[1-9][0-9]*)(?:\.(?:0|[1-9][0-9]*)){3}\.?$`)

func normalizeEndpoint(rawURL string) (string, error) {
	if strings.ContainsAny(rawURL, "\"<>\\^`{|}") || strings.ContainsFunc(rawURL, func(r rune) bool {
		return r <= ' ' || r == '\x7f'
	}) {
		return "", errors.New("HTTP or HTTPS URL contains invalid characters")
	}

	rawURL = defaultHTTPS(rawURL)
	parsed, parseErr := url.Parse(rawURL)
	if parseErr != nil || (parsed.Scheme != "http" && parsed.Scheme != "https") || parsed.Hostname() == "" {
		return "", errors.New("expected an absolute HTTP or HTTPS URL with a host")
	}
	host := parsed.Hostname()
	switch {
	case strings.HasPrefix(parsed.Host, "["):
		addr, err := netip.ParseAddr(host)
		if err != nil || !addr.Is6() {
			return "", errors.New("HTTP or HTTPS URL contains an invalid IPv6 address")
		}
	case strings.ContainsAny(host, "%:[]"):
		return "", errors.New("HTTP or HTTPS URL contains an invalid host")
	case dottedDecimalIPv4.MatchString(host):
		if _, err := netip.ParseAddr(strings.TrimSuffix(host, ".")); err != nil {
			return "", errors.New("HTTP or HTTPS URL contains an invalid IPv4 address")
		}
	}
	if port := parsed.Port(); port != "" {
		if _, err := strconv.ParseUint(port, 10, 16); err != nil {
			return "", errors.New("HTTP or HTTPS URL contains an invalid port")
		}
	}
	return rawURL, nil
}

func defaultHTTPS(rawURL string) string {
	authority := rawURL
	if end := strings.IndexAny(authority, "/?#"); end >= 0 {
		authority = authority[:end]
	}
	host, port, hasColon := strings.Cut(authority, ":")
	if hasColon && !strings.HasPrefix(host, "[") {
		// In a schemeless address, a colon after the host introduces a numeric port.
		if _, err := strconv.ParseUint(port, 10, 16); err != nil {
			return rawURL
		}
	}
	return "https://" + rawURL
}
