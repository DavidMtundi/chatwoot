const files = import.meta.glob('../locale/nl/*.json', {
  eager: true,
  import: 'default',
});

export default Object.assign({}, ...Object.values(files));
