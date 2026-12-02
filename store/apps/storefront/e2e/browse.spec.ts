import { expect, test, type Locator, type Page } from "@playwright/test"
import { mkdir } from "node:fs/promises"
import path from "node:path"

const screenshotDir = path.join(__dirname, "screenshots")

async function saveScreenshot(page: Page, name: string) {
  await mkdir(screenshotDir, { recursive: true })
  await page.screenshot({
    path: path.join(screenshotDir, name),
    fullPage: true,
  })
}

async function visibleText(locator: Locator) {
  return (await locator.innerText()).replace(/\s+/g, " ").trim()
}

test("browse home, store, a product, and search", async ({ page }) => {
  await page.goto("/")
  await expect(page).toHaveTitle("Waradise")
  await expect(
    page.getByRole("heading", { name: "Waradise" })
  ).toBeVisible()
  await expect(page.getByText("The shop is being prepared.")).toBeVisible()
  await expect(page.getByTestId("nav-store-link")).toHaveText("Waradise")
  await expect(page.getByText("Ecommerce Starter Template")).toHaveCount(0)
  await saveScreenshot(page, "home.png")

  await page.getByRole("link", { name: "Browse the store" }).click()
  await expect(page).toHaveURL(/\/store/)
  const list = page.getByTestId("products-list")
  const empty = page.getByTestId("no-products")
  const loadError = page.getByTestId("products-error")
  await expect(list.or(empty).or(loadError)).toBeVisible()

  if (await loadError.isVisible()) {
    throw new Error(
      `product list failed to load: ${await visibleText(loadError)}`
    )
  }

  if (await empty.isVisible()) {
    throw new Error("product list is empty")
  }

  const cards = list.getByTestId("product-wrapper")
  expect(await cards.count(), "product list is empty").toBeGreaterThan(0)
  await saveScreenshot(page, "store.png")

  // Demo products are priced in the store's currencies. The original starter
  // products can show an indexed price in the grid and still have no price for
  // the default region on the detail page.
  const productLink = list.locator('a[href*="/products/demo-"]').first()
  await expect(
    productLink,
    "product list has no priced demo product"
  ).toBeVisible()

  const listingTitle = await visibleText(
    productLink.getByTestId("product-title")
  )
  expect(listingTitle, "product list is missing a title").not.toEqual("")

  await productLink.click()
  await expect(page).toHaveURL(/\/products\//)

  const product = page.getByTestId("product-container")
  const title = product.locator("#product-info").getByTestId("product-title")
  const price = product.getByTestId("product-price")
  const image = product.locator("img[alt^='Product image']").first()

  await expect(title, "product page is missing its title").toBeVisible()
  expect(
    await visibleText(title),
    "product page is missing its title"
  ).not.toEqual("")

  await expect(price, "product page is missing its price").toBeVisible()
  expect(
    await visibleText(price),
    "product page is missing its price"
  ).not.toEqual("")

  await expect(image, "product page is missing its image").toBeVisible()
  await expect(
    image,
    "product page is missing its image"
  ).toHaveAttribute("src", /\S/)
  await saveScreenshot(page, "product.png")

  const query =
    listingTitle.split(" ").find((word) => word.length > 2) ?? listingTitle
  await page.goto(`/search?q=${encodeURIComponent(query)}`)
  await expect(page.getByTestId("search-container")).toBeVisible()
  await expect(
    page.getByRole("heading", {
      name: new RegExp(`Search results for "${query}"`),
    })
  ).toBeVisible()

  const results = page
    .getByTestId("search-results")
    .getByTestId("product-wrapper")
  await expect(results.first()).toBeVisible()
  expect(await results.count(), "search returned no products").toBeGreaterThan(0)
  await saveScreenshot(page, "search.png")
})
