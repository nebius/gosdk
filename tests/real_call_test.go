package tests_test

import (
	"context"
	"testing"

	"github.com/stretchr/testify/require"
	"google.golang.org/grpc/codes"
	"google.golang.org/grpc/status"

	"github.com/nebius/gosdk"
	computepb "github.com/nebius/gosdk/proto/nebius/compute/v1"
)

func TestRealCall_WithoutCreds(t *testing.T) {
	t.Parallel()
	ctx := context.Background()

	sdk, err := gosdk.New(ctx, gosdk.WithUserAgentPrefix("test-real-call-no-creds"))
	require.NoError(t, err)

	t.Cleanup(func() {
		require.NoError(t, sdk.Close())
	})

	diskService := sdk.Services().Compute().V1().Disk()
	_, err = diskService.List(ctx, &computepb.ListDisksRequest{ParentId: "project-e00aaaaaaaaaaaaaaa"})
	code := status.Code(err)
	require.True(t, code == codes.Unauthenticated || code == codes.NotFound,
		"expected Unauthenticated or NotFound, got %s: %v", code, err)
}
