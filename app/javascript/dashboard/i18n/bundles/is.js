const files = import.meta.glob('../locale/is/*.json', {
  eager: true,
  import: 'default',
});

export default Object.assign({}, ...Object.values(files));
