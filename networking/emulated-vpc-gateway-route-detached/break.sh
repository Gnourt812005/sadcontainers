#!/usr/bin/env bash
# SPOILER: initialize an emulated VPC with a detached gateway and stale routing.
set -euo pipefail
podman exec -i "${LAB_PROJECT}_emulator_1" bash -s <<'SETUP'
set -euo pipefail
cat > /state/data.json <<'JSON'
{"vpc":"vpc-01aabbcc112233445","subnet":"subnet-01aabbcc112233445","gateway":"igw-01aabbcc112233445","retired":"igw-09988776655443322","table":"rtb-01aabbcc112233445","other":"rtb-09988776655443322","association":"rtbassoc-01aabbcc112233445","attached":false,"route":"igw-09988776655443322","associated":"rtb-09988776655443322"}
JSON
cat > /etc/profile.d/local-aws.sh <<'ENV'
export AWS_ACCESS_KEY_ID=local AWS_SECRET_ACCESS_KEY=local AWS_DEFAULT_REGION=us-east-1 AWS_ENDPOINT_URL=http://localhost:4566 AWS_PAGER="" AWS_MAX_ATTEMPTS=1
ENV
cat > /state/server.py.tmp <<'PY'
import json, os, urllib.parse, xml.etree.ElementTree as ET
from http.server import BaseHTTPRequestHandler, HTTPServer
P='/state/data.json'
NS='http://ec2.amazonaws.com/doc/2016-11-15/'
def elem(parent, name, value=None):
    node=ET.SubElement(parent,name)
    if value is not None: node.text=str(value)
    return node
def item(parent): return elem(parent,'item')
class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args): pass
    def do_POST(self):
        q=urllib.parse.parse_qs(self.rfile.read(int(self.headers['Content-Length'])).decode())
        get=lambda k: q.get(k,[''])[0]
        action=get('Action')
        with open(P) as f: d=json.load(f)
        root=ET.Element(action+'Response',xmlns=NS)
        elem(root,'requestId','local-request')
        def fail(message):
            self.send_response(400); self.send_header('Content-Type','text/xml'); self.end_headers()
            self.wfile.write(('<Response><Errors><Error><Code>InvalidParameterValue</Code><Message>'+message+'</Message></Error></Errors><RequestID>local</RequestID></Response>').encode())
        def valid(k,v): return get(k)==v
        if action=='DescribeVpcs':
            x=item(elem(root,'vpcSet')); elem(x,'vpcId',d['vpc']); elem(x,'state','available'); elem(x,'cidrBlock','10.42.0.0/16')
        elif action=='DescribeSubnets':
            x=item(elem(root,'subnetSet')); elem(x,'subnetId',d['subnet']); elem(x,'vpcId',d['vpc']); elem(x,'state','available'); elem(x,'cidrBlock','10.42.1.0/24')
            tags=elem(x,'tagSet'); t=item(tags); elem(t,'key','Name'); elem(t,'value','public')
        elif action=='DescribeInternetGateways':
            s=elem(root,'internetGatewaySet')
            for gw in (d['gateway'],d['retired']):
                x=item(s); elem(x,'internetGatewayId',gw); attachments=elem(x,'attachmentSet')
                if gw==d['gateway'] and d['attached']:
                    a=item(attachments); elem(a,'vpcId',d['vpc']); elem(a,'state','available')
                tags=elem(x,'tagSet'); t=item(tags); elem(t,'key','Name'); elem(t,'value','public-gateway' if gw==d['gateway'] else 'retired-gateway')
        elif action=='DescribeRouteTables':
            s=elem(root,'routeTableSet')
            for table in (d['table'],d['other']):
                x=item(s); elem(x,'routeTableId',table); elem(x,'vpcId',d['vpc']); routes=elem(x,'routeSet')
                r=item(routes); elem(r,'destinationCidrBlock','10.42.0.0/16'); elem(r,'gatewayId','local'); elem(r,'state','active'); elem(r,'origin','CreateRouteTable')
                if table==d['table']:
                    r=item(routes); elem(r,'destinationCidrBlock','0.0.0.0/0'); elem(r,'gatewayId',d['route']); elem(r,'state','active' if d['route']==d['gateway'] and d['attached'] else 'blackhole'); elem(r,'origin','CreateRoute')
                assocs=elem(x,'associationSet')
                if table==d['associated']:
                    a=item(assocs); elem(a,'routeTableAssociationId',d['association']); elem(a,'routeTableId',table); elem(a,'subnetId',d['subnet']); elem(a,'main','false'); st=elem(a,'associationState'); elem(st,'state','associated')
                tags=elem(x,'tagSet'); t=item(tags); elem(t,'key','Name'); elem(t,'value','public-routes' if table==d['table'] else 'private-routes')
        elif action=='AttachInternetGateway':
            if not valid('InternetGatewayId',d['gateway']) or not valid('VpcId',d['vpc']): return fail('Unknown gateway or VPC')
            d['attached']=True; elem(root,'return','true')
        elif action=='DetachInternetGateway':
            if not valid('InternetGatewayId',d['gateway']) or not valid('VpcId',d['vpc']): return fail('Unknown gateway or VPC')
            d['attached']=False; elem(root,'return','true')
        elif action in ('ReplaceRoute','CreateRoute'):
            if not valid('RouteTableId',d['table']) or not valid('DestinationCidrBlock','0.0.0.0/0') or get('GatewayId') not in (d['gateway'],d['retired']): return fail('Unknown route or gateway')
            d['route']=get('GatewayId'); elem(root,'return','true')
        elif action=='ReplaceRouteTableAssociation':
            if not valid('AssociationId',d['association']) or get('RouteTableId') not in (d['table'],d['other']): return fail('Unknown association or table')
            d['associated']=get('RouteTableId'); elem(root,'newAssociationId',d['association'])
        elif action=='AssociateRouteTable':
            if not valid('SubnetId',d['subnet']) or get('RouteTableId') not in (d['table'],d['other']): return fail('Unknown subnet or table')
            d['associated']=get('RouteTableId'); elem(root,'associationId',d['association']); st=elem(root,'associationState'); elem(st,'state','associated')
        else: return fail('Unsupported action')
        with open(P+'.tmp','w') as f: json.dump(d,f)
        os.replace(P+'.tmp',P)
        body=ET.tostring(root,encoding='utf-8',xml_declaration=True)
        self.send_response(200); self.send_header('Content-Type','text/xml'); self.send_header('Content-Length',str(len(body))); self.end_headers(); self.wfile.write(body)
HTTPServer(('0.0.0.0',4566),Handler).serve_forever()
PY
mv /state/server.py.tmp /state/server.py
cat > /state/audit.sh.tmp <<'AUDIT'
#!/usr/bin/env bash
set -euo pipefail
export AWS_ACCESS_KEY_ID=local AWS_SECRET_ACCESS_KEY=local AWS_DEFAULT_REGION=us-east-1 AWS_ENDPOINT_URL=http://emulator:4566 AWS_PAGER="" AWS_MAX_ATTEMPTS=1
for i in {1..20}; do aws ec2 describe-vpcs >/dev/null 2>&1 && break; sleep 0.2; done
aws ec2 describe-internet-gateways --output json | python3 -c 'import json,sys; d=json.load(sys.stdin); assert any(g["InternetGatewayId"]=="igw-01aabbcc112233445" and any(a["VpcId"]=="vpc-01aabbcc112233445" and a["State"]=="available" for a in g["Attachments"]) for g in d["InternetGateways"])' || { echo 'Gateway attachment is invalid'; exit 1; }
aws ec2 describe-route-tables --output json | python3 -c 'import json,sys; d=json.load(sys.stdin); assert any(t["RouteTableId"]=="rtb-01aabbcc112233445" and t["VpcId"]=="vpc-01aabbcc112233445" and any(a.get("SubnetId")=="subnet-01aabbcc112233445" and a.get("AssociationState",{}).get("State")=="associated" for a in t["Associations"]) and any(r.get("DestinationCidrBlock")=="0.0.0.0/0" and r.get("GatewayId")=="igw-01aabbcc112233445" and r.get("State")=="active" for r in t["Routes"]) for t in d["RouteTables"])' || { echo 'Subnet route is invalid'; exit 1; }
echo 'Public subnet audit passed'
AUDIT
mv /state/audit.sh.tmp /state/audit.sh
SETUP
