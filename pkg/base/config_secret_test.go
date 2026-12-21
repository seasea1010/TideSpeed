package base

import "testing"

func TestMaskAndRestoreSecrets(t *testing.T) {
	stored := &DownloaderStoreConfig{
		API:        &APIServerConfig{Token: "real-token"},
		Proxy:      &DownloaderProxyConfig{Usr: "user", Pwd: "real-password"},
		VirusTotal: &VirusTotalConfig{APIKey: "vt-key"},
	}

	masked := stored.Clone()
	masked.MaskSecrets()
	if masked.API.Token != SecretMask || masked.Proxy.Pwd != SecretMask || masked.VirusTotal.APIKey != SecretMask {
		t.Fatalf("secrets not masked: %+v / %+v", masked.API, masked.Proxy)
	}
	if masked.Proxy.Usr != "user" {
		t.Fatalf("proxy user should stay visible, got %q", masked.Proxy.Usr)
	}
	if stored.API.Token != "real-token" {
		t.Fatal("MaskSecrets must not touch the stored config clone source")
	}

	// Sending the masked config back keeps the stored secrets.
	roundTrip := masked.Clone()
	roundTrip.RestoreMaskedSecrets(stored)
	if roundTrip.API.Token != "real-token" || roundTrip.Proxy.Pwd != "real-password" || roundTrip.VirusTotal.APIKey != "vt-key" {
		t.Fatalf("masked round trip lost secrets: %+v / %+v", roundTrip.API, roundTrip.Proxy)
	}

	// An explicit empty value still clears the secret.
	cleared := &DownloaderStoreConfig{
		API:   &APIServerConfig{Token: ""},
		Proxy: &DownloaderProxyConfig{Pwd: ""},
	}
	cleared.RestoreMaskedSecrets(stored)
	if cleared.API.Token != "" || cleared.Proxy.Pwd != "" {
		t.Fatal("empty secret must stay cleared")
	}

	// A mask with nothing stored must not be persisted as a literal.
	orphan := &DownloaderStoreConfig{
		API:   &APIServerConfig{Token: SecretMask},
		Proxy: &DownloaderProxyConfig{Pwd: SecretMask},
	}
	orphan.RestoreMaskedSecrets(&DownloaderStoreConfig{})
	if orphan.API.Token != "" || orphan.Proxy.Pwd != "" {
		t.Fatal("mask without a stored secret must be cleared")
	}

	// Unset secrets stay empty when masked, so "not set" is visible.
	unset := &DownloaderStoreConfig{API: &APIServerConfig{}, Proxy: &DownloaderProxyConfig{}}
	unset.MaskSecrets()
	if unset.API.Token != "" || unset.Proxy.Pwd != "" {
		t.Fatal("unset secrets must stay empty")
	}

	var nilConfig *DownloaderStoreConfig
	nilConfig.MaskSecrets()
	nilConfig.RestoreMaskedSecrets(stored)
}
