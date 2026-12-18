# The pixels of an image

Internal reader used by
[`register_images()`](https://biocfm.github.io/img.matching/reference/register_images.md).
Returns the pixels of an image as a (height x width) matrix or a (height
x width x channels) array, indexed `[row, column, channel]`. Nothing is
converted to gray in R: the C++ code does it with `cv::cvtColor()`, and
SimpleITK for the B-spline step. Gray and gray + alpha images give their
first channel, RGB and RGBA images their luminance,
`0.299 R + 0.587 G + 0.114 B`. Images from other packages (e.g.
'magick') are not supported directly; convert them to an EBImage `Image`
first.

## Usage

``` r
.as_image_data(x, ...)
```

## Arguments

- x:

  An image: a matrix (taken to be height x width already), an EBImage
  `Image` (stored as width x height, so it is transposed), the path to a
  tif or png file, or an `ImageArray` (a pyramidal image from the
  'ImageArray' package).

- ...:

  Passed to methods (e.g. `channel` or `level`). `channel` (default 1)
  picks the plane to use from an image with several gray channels or
  frames: an EBImage `Image` in `Grayscale` mode with a third dimension,
  or a multi-channel or multi-page tif. It is not used for colour
  images, nor for png files. Values are not rescaled, so a 16 bit tif
  keeps its 0-65535 range. `level` (default 1, the full resolution)
  picks the level of an `ImageArray`; only that level is read. If it is
  in a local zarr store and img.matching was built with 'Rcppz5' (see
  [`register_images()`](https://biocfm.github.io/img.matching/reference/register_images.md)),
  it is not read in R: the method returns `list(path, axes)` for the C++
  code to read it (unless `in_r = TRUE`, for the B-spline step). Its
  channels (a `c` axis) are treated as an array's (at most 4); any `z`
  or `t` axis must have a single plane.
