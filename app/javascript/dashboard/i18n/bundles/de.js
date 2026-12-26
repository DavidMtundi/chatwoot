const files = import.meta.glob('../locale/de/*.json', {
  eager: true,
  import: 'default',
});

export default Object.assign({}, ...Object.values(files));
