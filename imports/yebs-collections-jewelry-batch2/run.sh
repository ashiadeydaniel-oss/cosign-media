#!/usr/bin/env bash
# Lists yebs Collections jewellery batch 2. Run from the backend folder: bash run.sh <commit>
set -u
U="https://raw.githubusercontent.com/ashiadeydaniel-oss/cosign-media/${1:?commit}/imports/yebs-collections-jewelry-batch2"
D=/tmp/yebs2
stop() { echo "STOPPED: $1"; exit 1; }
rm -rf "$D"; mkdir -p "$D/photos"
curl -fsSL "$U/manifest.json" -o "$D/manifest.json" || stop "could not download the list"
keys=$(python -c "import json;print(*[p['key'] for p in json.load(open('$D/manifest.json'))['products']])")
for k in $keys; do for v in a-model b-front c-detail; do
  curl -fsSL "$U/photos/${k}_$v.jpg" -o "$D/photos/${k}_$v.jpg" || stop "photo missing: $k $v"
done; done
python manage.py shell -c '
import json
from django.db.models import Q
from apps.products.models import Product
j = "Jewelry & Watches"
new = {p["name"] for p in json.load(open("/tmp/yebs2/manifest.json"))["products"]}
q = Product.objects.filter(seller__store_slug__iexact="yebs-collections", is_deleted=False).filter(Q(category__name=j) | Q(category__parent__name=j) | Q(category__parent__parent__name=j)).exclude(name__in=new)
print("OLD_LEFT=%d" % q.count())
' | tee "$D/check.log"
grep -q "OLD_LEFT=0$" "$D/check.log" || stop "the old jewellery is still there. Run the remove command first."
python manage.py import_product_folder "$D" --dry-run | tee "$D/dry.log"
grep -q " 0 need fixing" "$D/dry.log" || stop "something needs fixing above"
python manage.py import_product_folder "$D" --approve --reviewer admin@cosign.com
