# Python EDA Exports - Zara Global Retail Analytics (Part 3)

Because `sales_clean.csv` (~763 MB) and `customer_summary.csv` (~119 MB) exceed GitHub's 100 MB file-size limit, they are excluded from this repository and hosted externally.

## Download Links
* **`sales_clean.csv`** (~763 MB, 6,415,456 clean transaction lines): [https://1drv.ms/x/c/45302552de16fd12/IQDdGBZDHAuvRbsXyyTkQ6l4AQct4zbtKSHrz_07Xenuc6M?e=zcCCER]
* **`customer_summary.csv`** (~119 MB, 1,283,707 active customer rows): [https://1drv.ms/x/c/45302552de16fd12/IQAUiO3aoTFpSKSLcfOxbiAEAWKc-ocmO8PXrNbFmRblGbo?e=bTkama]

## Regenerating Locally
Run `Python/build_customer_summary.ipynb` against the raw Kaggle dataset (`EXCEL/transactions.csv`, `customers.csv`, `products.csv`, `stores.csv`, `employees.csv`, `discounts.csv`).

## Canonical Anchors
* **Gross Sales (USD):** `$299,201,711.57`
* **Refunds (USD):** `$16,697,307.57`
* **Net Sales (USD):** `$282,504,404.00`
* **Gross Margin %:** `61.27%`
* **Fixed FX Rates:** USD `1.00`, EUR `1.08`, GBP `1.27`, CNY `0.14`
