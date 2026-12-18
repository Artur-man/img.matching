# Skip if torch is not supported for a build
skip_if_torch_unsupported()

# function to apply coarse warp of an image with EBImage
.coarse_warp <- function(moving, A, dim_out) {
  EBImage::affine(x = EBImage::Image(t(moving)), m = t(A),
                  output.dim = rev(dim_out), filter = "bilinear")
}

test_that("invalid fine_alignment is rejected", {
  m <- matrix(runif(64), 8, 8)
  expect_error(register_images(m, m, fine_alignment = "foo"), "should be one of")
})

test_that("b-spline cannot follow a homography", {
  m <- matrix(runif(64), 8, 8)
  # rejected before SimpleITK is even looked for, so no skip_if_no_simpleitk()
  expect_error(register_images(m, m, transformation = "homography",
                               fine_alignment = "b-spline"),
               "affine coarse transformation")
})

test_that("b-spline without SimpleITK fails early with installation instructions", {
  skip_if(requireNamespace("SimpleITK", quietly = TRUE), "SimpleITK is installed")
  m <- matrix(runif(64), 8, 8)
  expect_error(register_images(m, m, fine_alignment = "b-spline"), "SimpleITK.foyer")
})

test_that("the coarse warp works in (x = column, y = row) coordinates", {
  # (height x width) matrix, 10 rows x 12 columns, one bright pixel at row 2, column 5
  m <- matrix(0, 10, 12)
  m[2, 5] <- 1
  # shift by 3 columns (x) and 4 rows (y), onto a grid of 8 rows x 20 columns
  w <- .coarse_warp(m, cbind(diag(2), c(3, 4)), dim_out = c(8, 20))
  expect_s4_class(w, "Image")
  expect_equal(dim(w), c(20, 8))                  # EBImage is [x, y]
  d <- EBImage::imageData(w)
  expect_equal(which(d == max(d), arr.ind = TRUE, useNames = FALSE), matrix(c(8, 6), 1))
  expect_equal(max(d), 1)
})

# images: not square, so that x and y cannot be mixed up unnoticed
img <- nuclei_image()[1:360, 1:240]
ref <- EBImage::rotate(img, angle = 30, bg.col = 0)

test_that("the B-spline step converts images to gray in SimpleITK, as OpenCV does", {
  skip_if_no_simpleitk()
  # [x, y, channel]: one pixel each of red, green, blue and alpha (ignored)
  a <- array(0, dim = c(12, 10, 4))
  a[cbind(5:8, 2, 1:4)] <- 1
  g <- SimpleITK::as.array(.sitk_gray(a))
  expect_equal(dim(g), c(12, 10))
  expect_equal(g[5:8, 2], c(0.299, 0.587, 0.114, 0), tolerance = 1e-6)
  expect_equal(SimpleITK::as.array(.sitk_gray(a[, , 1:2])), a[, , 1])   # gray + alpha
  expect_equal(SimpleITK::as.array(.sitk_gray(a[, , 1])), a[, , 1])
})

# Mean absolute difference to the fixed image after the coarse warp and after the
# B-spline step, as register_images() applies them (the fitted parameters themselves
# cannot be compared between runs: RANSAC is random, and Elastix amplifies the tiny
# differences in the coarse warp).
alignment_errors <- function(reg) {
  mad <- function(a, b) mean(abs(EBImage::imageData(a) - EBImage::imageData(b)))
  coarse <- .coarse_warp(.as_image_data(img), reg$transformation, dim_out = rev(dim(ref)))
  aligned <- bspline(coarse, reg$bspline_transformation, verbose = FALSE)
  expect_equal(dim(aligned), dim(ref))
  c(coarse = mad(coarse, ref), aligned = mad(aligned, ref))
}

test_that("SIFT+B-spline alignment", {
  skip_if_no_simpleitk()
  reg <- register_images(moving = img, fixed = ref, detector = "sift",
                         fine_alignment = "b-spline")
  expect_type(reg$bspline_transformation, "list")
  expect_equal(rotation_degrees(reg$transformation), 30, tolerance = 0.03)
  # a transposed image would end up about 0.02 away from the fixed one
  expect_lt(alignment_errors(reg)[["aligned"]], 0.005)
})

test_that("B-spline alignment of (height x width) matrices aligns like Images do", {
  skip_if_no_simpleitk()
  reg <- register_images(moving = t(EBImage::imageData(img)),
                         fixed = t(EBImage::imageData(ref)), detector = "sift",
                         fine_alignment = "b-spline")
  expect_equal(rotation_degrees(reg$transformation), 30, tolerance = 0.03)
  expect_lt(alignment_errors(reg)[["aligned"]], 0.005)
})

test_that("B-spline alignment of colour images", {
  skip_if_no_simpleitk()
  # gray content in all three channels: its luminance is the gray image itself
  colour <- function(x) {
    d <- EBImage::imageData(x)
    EBImage::Image(array(c(d, d, d), c(dim(d), 3)), colormode = "Color")
  }
  reg <- register_images(moving = colour(img), fixed = colour(ref), detector = "sift",
                         fine_alignment = "b-spline")
  expect_equal(rotation_degrees(reg$transformation), 30, tolerance = 0.03)
  expect_lt(alignment_errors(reg)[["aligned"]], 0.005)
})
