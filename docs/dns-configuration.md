# DNS Configuration Guide

## Overview

This guide explains how to configure DNS for your Cloud Run application with proper domain setup and TLS 1.2+ enforcement.

## Domain Configuration

### 1. Update Domain Settings

Edit your `terraform.tfvars` file with your actual domain:

```hcl
# Domain Configuration
domain_name       = "yourcompany.com"    # Your root domain
subdomain_prefix  = ""                   # Environment prefix (optional)
enable_cdn        = true                 # Enable Cloud CDN
```

### 2. Environment-Specific Domains

The system automatically creates environment-specific domains:

- **Development**: `dev.yourcompany.com`
- **Staging**: `stage.yourcompany.com` 
- **Production**: `yourcompany.com` (or `www.yourcompany.com`)

### 3. Custom Subdomain Prefix

You can override the default prefix:

```hcl
# For custom staging domain: api-staging.yourcompany.com
subdomain_prefix = "api-staging"
```

## DNS Setup

### 1. Get Load Balancer IP

After deployment, get the external IP:

```bash
terraform output load_balancer_ip
# Output: 34.102.136.180
```

### 2. Configure DNS Records

Add these DNS records in your domain registrar:

#### For Development/Staging:
```
Type: A
Name: dev (or stage)
Value: 34.102.136.180
TTL: 300
```

#### For Production:
```
# Root domain
Type: A
Name: @
Value: 34.102.136.180
TTL: 300

# WWW subdomain (redirects to root)
Type: A  
Name: www
Value: 34.102.136.180
TTL: 300
```

### 3. Verify DNS Propagation

```bash
# Check DNS resolution
nslookup dev.yourcompany.com
dig dev.yourcompany.com

# Test HTTPS access
curl -I https://dev.yourcompany.com/health
```

## SSL/TLS Configuration

### TLS 1.2+ Enforcement

The infrastructure automatically enforces:

- **Minimum TLS Version**: 1.2
- **SSL Profile**: Modern (strong cipher suites only)
- **HSTS**: Enabled with 1-year max-age
- **Certificate**: Google-managed SSL certificates

### Supported Cipher Suites

```
TLS_ECDHE_ECDSA_WITH_AES_128_GCM_SHA256
TLS_ECDHE_ECDSA_WITH_AES_256_GCM_SHA384
TLS_ECDHE_RSA_WITH_AES_128_GCM_SHA256
TLS_ECDHE_RSA_WITH_AES_256_GCM_SHA384
TLS_ECDHE_ECDSA_WITH_CHACHA20_POLY1305
TLS_ECDHE_RSA_WITH_CHACHA20_POLY1305
```

### Certificate Management

Google Cloud automatically:
- Provisions SSL certificates
- Handles certificate renewal
- Validates domain ownership
- Supports multiple domains per certificate

## Security Headers

### Application-Level Headers

The web service automatically sets:

```javascript
// HSTS
Strict-Transport-Security: max-age=31536000; includeSubDomains; preload

// Content Security Policy
Content-Security-Policy: default-src 'self'; script-src 'self' 'unsafe-inline'

// Other security headers
X-Frame-Options: DENY
X-Content-Type-Options: nosniff
X-XSS-Protection: 1; mode=block
Referrer-Policy: strict-origin-when-cross-origin
```

### Load Balancer Headers

```
X-Forwarded-Proto: https
X-Forwarded-For: {client_ip}
X-API-Gateway: cloud-run (for API services)
```

## HTTPS Redirects

### Automatic Redirections

1. **HTTP to HTTPS**: All HTTP traffic redirects to HTTPS
2. **WWW to Root** (production): `www.yourcompany.com` → `yourcompany.com`
3. **Application-level**: Node.js app enforces HTTPS in production

### Custom Redirects

Add custom redirects in the URL map:

```hcl
path_rule {
  paths = ["/old-path"]
  url_redirect {
    path_redirect = "/new-path"
    redirect_response_code = "MOVED_PERMANENTLY_DEFAULT"
  }
}
```

## CDN Configuration

### Cloud CDN Settings

- **Cache Mode**: Cache all static content
- **Default TTL**: 1 hour
- **Max TTL**: 24 hours
- **Negative Caching**: 2 minutes for 404/410 errors

### Cache Control

Set cache headers in your application:

```javascript
// Cache static assets for 1 year
app.use('/static', express.static('public', {
  maxAge: '1y',
  etag: true
}));

// No cache for API responses
app.use('/api', (req, res, next) => {
  res.set('Cache-Control', 'no-cache, no-store, must-revalidate');
  next();
});
```

## Testing & Validation

### SSL/TLS Testing

```bash
# Test SSL configuration
openssl s_client -connect yourcompany.com:443 -tls1_2

# Check certificate details
echo | openssl s_client -servername yourcompany.com -connect yourcompany.com:443 2>/dev/null | openssl x509 -noout -dates

# Test cipher suites
nmap --script ssl-enum-ciphers -p 443 yourcompany.com
```

### Security Headers Testing

```bash
# Check security headers
curl -I https://yourcompany.com

# Use online tools
# - https://securityheaders.com/
# - https://www.ssllabs.com/ssltest/
```

### Performance Testing

```bash
# Check CDN performance
curl -I https://yourcompany.com/static/logo.png

# Test from different locations
curl -H "CF-IPCountry: US" https://yourcompany.com
```

## Troubleshooting

### Common Issues

#### SSL Certificate Not Ready
```bash
# Check certificate status
gcloud compute ssl-certificates describe dev-project-ssl-cert --global

# Wait for ACTIVE status (can take 15-60 minutes)
```

#### Domain Not Resolving
```bash
# Check DNS propagation
dig +trace yourcompany.com

# Verify A record
nslookup yourcompany.com 8.8.8.8
```

#### Mixed Content Warnings
- Ensure all resources use HTTPS URLs
- Check CSP headers for blocked content
- Use relative URLs where possible

#### Cache Issues
```bash
# Clear CDN cache
gcloud compute url-maps invalidate-cdn-cache url-map-name --path "/*"

# Test with cache bypass
curl -H "Cache-Control: no-cache" https://yourcompany.com
```

### Debug Commands

```bash
# Check load balancer status
gcloud compute forwarding-rules list --global

# View SSL policy details  
gcloud compute ssl-policies describe policy-name --global

# Check backend health
gcloud compute backend-services get-health backend-name --global
```

## Best Practices

### Security
1. **Always use HTTPS**: Never serve content over HTTP
2. **Strong CSP**: Implement Content Security Policy
3. **HSTS Preload**: Submit domain to HSTS preload list
4. **Regular Updates**: Keep SSL policies and certificates current

### Performance
1. **Enable CDN**: Use Cloud CDN for static content
2. **Optimize Images**: Use WebP format and compression
3. **Minify Assets**: Compress CSS, JS, and HTML
4. **Use HTTP/2**: Leverage multiplexing and server push

### Monitoring
1. **Certificate Expiry**: Monitor SSL certificate expiration
2. **DNS Changes**: Track DNS propagation and changes
3. **Performance**: Monitor CDN hit rates and latency
4. **Security**: Alert on failed SSL handshakes

## Support

### Documentation
- [Google Cloud Load Balancing](https://cloud.google.com/load-balancing/docs)
- [SSL Certificates](https://cloud.google.com/load-balancing/docs/ssl-certificates)
- [Cloud CDN](https://cloud.google.com/cdn/docs)

### Contact
- Platform Team: platform@yourcompany.com
- Security Team: security@yourcompany.com
- DNS Provider Support: [Provider specific]
